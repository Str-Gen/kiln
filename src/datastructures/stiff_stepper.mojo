"""Separable Hamiltonian and dense stiff ODE steps."""
from std.collections import Array, ImmSpan
from std.math import nan, inf, isfinite, sqrt
from std.sys import size_of
from .dense_matrix import _factor_lu, _default_lu_tolerance, _solve_lu_into
from .time_stepping import (
    StepError,
    ControlledStep,
    StepStatus,
    _interior_step,
    _initial,
    _next_time,
    _evaluate,
    _all_finite,
    _check_tolerances,
)


def _reset(mut buf: List[Float64], n: Int):
    if len(buf) != n:
        buf = List[Float64](length=n, fill=nan[.float64]())
    else:
        for i in range(n):
            buf[i] = nan[.float64]()


def _flow[
    w: Int
](
    rate: Some[def(List[Float64], mut List[Float64])],
    stage: Int,
    source: List[Float64],
    mut work: List[Float64],
    mut state: List[Float64],
    dt: Float64,
) raises StepError:
    _reset(work, len(source))
    rate(source, work)
    if len(work) != len(source):
        raise StepError.invalid_derivative(stage)
    # Fuse both validity checks with the update. The scratch state
    # stays private until both stages have succeeded.
    var valid = True
    var finite = True
    var i = 0
    comptime if w > 1:
        comptime V = SIMD[DType.float64, w]
        var rates = SIMD[DType.bool, w](fill=True)
        var values = SIMD[DType.bool, w](fill=True)
        # SAFETY: source, work and state have the same length.
        # Load and store only full blocks after the callback.
        while i <= len(state) - w:
            var v = work.unsafe_ptr().unsafe_load[width=w](i)
            var q = state.unsafe_ptr().unsafe_load[width=w](i)
            var result = V(dt).fma(v, q)
            state.unsafe_ptr().unsafe_store[width=w](i, result)
            rates &= isfinite(v)
            values &= isfinite(result)
            i += w
        valid = rates.reduce_and()
        finite = values.reduce_and()
    while i < len(state):
        valid &= isfinite(work[i])
        state[i] = dt.fma(work[i], state[i])
        finite &= isfinite(state[i])
        i += 1
    if not valid:
        raise StepError.invalid_derivative(stage)
    if not finite:
        raise StepError.arithmetic_failure()


struct SeparableStepper[width: Int = 1](Copyable, Movable, Sized):
    """Own canonical coordinates and momenta for an autonomous system.

    Use q'=drift(p), p'=kick(q), with two non-raising callbacks.
    Each must fill a finite derivative without changing its length.
    Construction, copies and steps use O(n) work and space excluding
    callbacks. A failed stage leaves time and both vectors unchanged.
    End borrowed views before mutating, moving or dropping the solver.
    """

    var _time: Float64
    var _q: List[Float64]
    var _p: List[Float64]
    var _next_q: List[Float64]
    var _next_p: List[Float64]
    var _rate: List[Float64]

    def __init__(
        out self,
        time: Float64,
        position: ImmSpan[Float64, _],
        momentum: ImmSpan[Float64, _],
    ) raises StepError:
        """Copy finite nonempty inputs of equal length."""
        comptime assert Self.width in (
            1,
            2,
            4,
            8,
            16,
        ), "invalid separable width"
        if not isfinite(time):
            raise StepError.nonfinite_input()
        if len(position) != len(momentum):
            raise StepError.dimension_mismatch()
        self._time = time
        self._q = _initial(position)
        self._p = _initial(momentum)
        self._next_q = List[Float64](length=len(position), fill=0)
        self._next_p = List[Float64](length=len(position), fill=0)
        self._rate = List[Float64](length=len(position), fill=0)

    def __len__(self) -> Int:
        """Return the number of coordinate and momentum pairs."""
        return len(self._q)

    def position(self) -> ImmSpan[Float64, origin_of(self._q[0])]:
        """Borrow the accepted coordinates."""
        return self._q[:]

    def momentum(self) -> ImmSpan[Float64, origin_of(self._p[0])]:
        """Borrow the accepted momenta."""
        return self._p[:]

    def time(self) -> Float64:
        """Return the accepted time."""
        return self._time

    def _compose[
        k: Int
    ](
        mut self,
        drift: Some[def(List[Float64], mut List[Float64])],
        kick: Some[def(List[Float64], mut List[Float64])],
        step: Float64,
        a: Array[Float64, k],
        b: Array[Float64, k],
    ) raises StepError -> Int:
        var target = _next_time(self._time, step)
        var h = target - self._time
        for i in range(len(self)):
            self._next_q[i] = self._q[i]
            self._next_p[i] = self._p[i]
        var calls = 0
        for i in range(k):
            calls += 1
            _flow[Self.width](
                drift, calls, self._next_p, self._rate, self._next_q, h * a[i]
            )
            if b[i] != 0:
                calls += 1
                _flow[Self.width](
                    kick,
                    calls,
                    self._next_q,
                    self._rate,
                    self._next_p,
                    h * b[i],
                )
        swap(self._q, self._next_q)
        swap(self._p, self._next_p)
        self._time = target
        return calls

    def symplectic_euler(
        mut self,
        drift: Some[def(List[Float64], mut List[Float64])],
        kick: Some[def(List[Float64], mut List[Float64])],
        step: Float64,
    ) raises StepError -> Int:
        """Drift and then kick from the new position. Return two calls."""
        var unit: Array[Float64, 1] = [1]
        return self._compose(drift, kick, step, unit, unit)

    def mclachlan(
        mut self,
        drift: Some[def(List[Float64], mut List[Float64])],
        kick: Some[def(List[Float64], mut List[Float64])],
        step: Float64,
    ) raises StepError -> Int:
        """Take a symmetric fourth-order SB3A step. Return 11 calls.

        The sequence includes negative substeps. The final zero
        momentum update needs no derivative.
        """
        var a0 = Float64(0.40518861839525227722)
        var a1 = Float64(-0.28714404081652408900)
        var a2 = 0.5 - (a0 + a1)
        var b0 = Float64(-3) / 73
        var b1 = Float64(17) / 59
        var b2 = 1 - 2 * (b0 + b1)
        var a: Array[Float64, 6] = [a0, a1, a2, a2, a1, a0]
        var b: Array[Float64, 6] = [b0, b1, b2, b1, b0, 0]
        return self._compose(drift, kick, step, a, b)


@fieldwise_init
struct _Bands(ImplicitlyCopyable):
    """Furthest nonzero diagonals in the packed, pivoted factors."""

    var lower: Int
    var upper: Int


def _bands[w: Int](matrix: List[Float64], n: Int) -> _Bands:
    if n < 8:
        return _Bands(n, n)
    # Search inward from opposite corners. After each row, neither
    # search needs to look inside the band already established.
    var lower = 0
    var upper = 0
    for i in range(n):
        var last = n - 1 - i
        if last <= min(lower, upper):
            break
        var distance = last
        comptime if w > 1:
            # SAFETY: scan complete groups of columns below the diagonal.
            while distance - lower >= w:
                var block = matrix.unsafe_ptr().unsafe_load[width=w](
                    last * n + last - distance
                )
                if not block.eq(0).reduce_and():
                    break
                distance -= w
        while distance > lower and matrix[last * n + last - distance] == 0:
            distance -= 1
        lower = max(lower, distance)
        distance = last
        comptime if w > 1:
            # SAFETY: the w columns ending at i+distance are in row i.
            while distance - upper >= w:
                var block = matrix.unsafe_ptr().unsafe_load[width=w](
                    i * n + i + distance + 1 - w
                )
                if not block.eq(0).reduce_and():
                    break
                distance -= w
        while distance > upper and matrix[i * n + i + distance] == 0:
            distance -= 1
        upper = max(upper, distance)
    return _Bands(lower, upper)


def _factor[
    w: Int
](
    mut matrix: List[Float64],
    mut permutation: List[Int],
    mut peaks: List[Float64],
    scale: Float64,
) raises StepError -> _Bands:
    # Transform the checked Jacobian into the packed LU in place.
    # The candidate is invalid until the first solve, so it can store
    # column peaks. The next trial always resets the callback outputs.
    var n = len(permutation)
    if len(matrix) != n * n or not _all_finite[w](matrix):
        raise StepError.invalid_jacobian()
    for i in range(n):
        permutation[i] = i
        peaks[i] = 0
    for i in range(n):
        var start = i * n
        for j in range(n):
            matrix[start + j] *= -scale
        matrix[start + i] += 1
        var j = 0
        comptime if w > 1:
            while n - j >= w:
                # SAFETY: the row and peak vector both contain n elements.
                var entries = matrix.unsafe_ptr().unsafe_load[width=w](
                    start + j
                )
                var previous = peaks.unsafe_ptr().unsafe_load[width=w](j)
                peaks.unsafe_ptr().unsafe_store[width=w](
                    j, max(previous, abs(entries))
                )
                j += w
        while j < n:
            peaks[j] = max(peaks[j], abs(matrix[start + j]))
            j += 1
    # Finite Jacobian and scale can produce infinity but never NaN.
    # A nonfinite column always has an infinite peak.
    if not _all_finite[w](peaks):
        raise StepError.linear_failure()
    try:
        _factor_lu(matrix, permutation, peaks, _default_lu_tolerance(n))
    except:
        raise StepError.linear_failure()
    return _bands[w](matrix, n)


def _solve(
    matrix: List[Float64],
    permutation: List[Int],
    rhs: List[Float64],
    mut x: List[Float64],
    bands: _Bands,
) raises StepError:
    # Each stage grows once. Subsequent steps keep its capacity.
    x.clear()
    x.reserve(len(permutation))
    try:
        _solve_lu_into(matrix, permutation, rhs, x, bands.lower, bands.upper)
    except:
        raise StepError.linear_failure()


def _scaled_error(
    e: Float64, a: Float64, b: Float64, atol: Float64, rtol: Float64
) -> Float64:
    if e == 0:
        return 0
    var relative = rtol * max(abs(a), abs(b))
    var scale = atol + relative
    if scale == 0:
        return inf[.float64]()
    if not isfinite(scale):
        return (abs(e) * 0.5) / (atol * 0.5 + relative * 0.5)
    return abs(e) / scale


struct _RosenbrockHistory(ImplicitlyCopyable):
    """Previous accepted step and error, plus a rejection growth cap."""

    var step: Float64
    var error: Float64
    var absolute: Float64
    var relative: Float64
    var rejected: Bool

    def __init__(out self):
        self.step = 0
        self.error = 0
        self.absolute = 0
        self.relative = 0
        self.rejected = False

    def proposal(
        mut self,
        h: Float64,
        ratio: Float64,
        absolute: Float64,
        relative: Float64,
    ) -> Float64:
        if (
            absolute != self.absolute
            or relative != self.relative
            or (h > 0) != (self.step > 0)
        ):
            self.error = 0
            self.rejected = False
            self.absolute = absolute
            self.relative = relative
        var divisor = sqrt(sqrt(ratio)) / 0.9
        if ratio > 1:
            self.rejected = True
            if self.error == 0:
                # Remember the sign even before the first acceptance.
                self.step = h
            return h / min(Float64(5), divisor)
        if self.error > 0 and ratio > 0:
            # sqrt(ratio / sqrt(error)) avoids squaring a tiny ratio.
            var factor = sqrt(ratio / sqrt(self.error))
            var scale = self.step / h
            var predicted = scale * factor
            if not isfinite(scale) and factor < 1:
                predicted = (self.step * factor) / h
            divisor = max(divisor, predicted / 0.9)
        divisor = min(Float64(5), max(Float64(1) / 6, divisor))
        if self.rejected:
            divisor = max(divisor, Float64(1))
        self.step = h
        self.error = max(ratio, Float64(0.01))
        self.rejected = False
        var next_step = h / divisor
        return next_step if next_step != 0 and isfinite(next_step) else h


struct StiffStepper[width: Int = 1](Copyable, Movable, Sized):
    """Own a finite binary64 state and dense Jacobian workspace.

    Use a Dopri5-style derivative. Supply all n*n row-major partials
    of the derivative with respect to the state. Rosenbrock also
    needs n partials with respect to time at fixed state. Every
    callback must fill its outputs without changing their length.

    Copying and storage cost O(n*n). A failed attempt preserves the
    accepted state and time, invalidating any old estimate. End views
    before mutating, moving or dropping the solver. See docs/stiff-steps.md.
    """

    comptime Rates = Array[List[Float64], 6]
    var _state: List[Float64]
    var _time: Float64
    var _candidate: List[Float64]
    var _matrix: List[Float64]
    var _permutation: List[Int]
    var _partial: List[Float64]
    var _rhs: List[Float64]
    var _stages: Self.Rates
    var _estimated: Bool
    var _pending: Bool
    var _other_time: Float64
    var _history: _RosenbrockHistory

    def __init__(
        out self, time: Float64, state: ImmSpan[Float64, _]
    ) raises StepError:
        """Copy a nonempty finite vector. Check square storage before allocation.
        """
        comptime assert Self.width in (1, 2, 4, 8, 16), "invalid stiff width"
        if not isfinite(time):
            raise StepError.nonfinite_input()
        var n = len(state)
        if n > 0 and n > Int.max // size_of[Float64]() // n:
            raise StepError.dimension_mismatch()
        self._time = time
        self._state = _initial(state)
        self._candidate = List[Float64](length=n, fill=0)
        self._matrix = List[Float64](length=n * n, fill=0)
        self._permutation = List[Int](length=n, fill=0)
        self._partial = List[Float64](length=n, fill=0)
        self._rhs = List[Float64](length=n, fill=0)
        self._stages = Self.Rates(fill=List[Float64]())
        self._other_time = time
        self._history = _RosenbrockHistory()
        self._estimated = False
        self._pending = False

    def __len__(self) -> Int:
        """Return the number of components."""
        return len(self._state)

    def state(self) -> ImmSpan[Float64, origin_of(self._state[0])]:
        """Borrow the accepted state."""
        return self._state[:]

    def time(self) -> Float64:
        """Return the accepted time."""
        return self._time

    def _require_pending(self) raises StepError:
        if not self._pending:
            raise StepError.no_trial()

    def trial_time(self) raises StepError -> Float64:
        """Return the pending endpoint in O(1). Raise no_trial if absent."""
        self._require_pending()
        return self._other_time

    def trial_state(
        self,
    ) raises StepError -> ImmSpan[Float64, origin_of(self._candidate[0])]:
        """Borrow the pending solution in O(1). Raise no_trial if absent."""
        self._require_pending()
        return self._candidate[:]

    def stage(
        self, number: Int
    ) raises StepError -> ImmSpan[Float64, origin_of(self._stages[0][0])]:
        """Borrow a solved increment from the last successful trial in O(1).

        Stage numbers run from 1 through 6. The last is the embedded
        correction. Stages remain available after acceptance, until
        another attempt. Raise no_trial before checking the number.
        """
        if not self._estimated:
            raise StepError.no_trial()
        if number < 1 or number > 6:
            raise StepError.index_out_of_bounds()
        return self._stages[number - 1][:]

    def accept(mut self) raises StepError:
        """Commit a pending trial once in O(1). Raise no_trial if absent."""
        self._require_pending()
        swap(self._candidate, self._state)
        swap(self._other_time, self._time)
        self._pending = False

    def discard(mut self) raises StepError:
        """Invalidate a pending trial and its stages in O(1), or raise no_trial.
        """
        self._require_pending()
        self._pending = False
        self._estimated = False

    def estimate(
        self,
    ) raises StepError -> ImmSpan[Float64, origin_of(self._stages[5][0])]:
        """Borrow the last Rosenbrock correction. Raise no_trial otherwise."""
        if not self._estimated:
            raise StepError.no_trial()
        return self._stages[5][:]

    def error_ratio(
        self, absolute_tolerance: Float64, relative_tolerance: Float64
    ) raises StepError -> Float64:
        """Return the maximum scaled magnitude of the estimate in O(n).

        Scale each component by atol + rtol*max(abs(old),abs(new)).
        Zero error contributes zero even at zero scale. A nonzero
        numerator at zero scale contributes infinity.
        """
        _check_tolerances(absolute_tolerance, relative_tolerance)
        var estimate = self.estimate()
        var result = Float64(0)
        for i in range(len(self)):
            result = max(
                result,
                _scaled_error(
                    estimate[i],
                    self._state[i],
                    self._candidate[i],
                    absolute_tolerance,
                    relative_tolerance,
                ),
            )
        return result

    @inline(.always)
    def _ratios[
        w: Int
    ](self, i: Int, atol: Float64, rtol: Float64) -> SIMD[DType.float64, w]:
        # SAFETY: all callers have checked the estimate and a complete
        # group. The old and new states and correction have length n.
        var e = self._stages[5].unsafe_ptr().unsafe_load[width=w](i)
        var a = self._state.unsafe_ptr().unsafe_load[width=w](i)
        var b = self._candidate.unsafe_ptr().unsafe_load[width=w](i)
        comptime if w == 1:
            return SIMD[DType.float64, w](
                _scaled_error(e[0], a[0], b[0], atol, rtol)
            )
        else:
            comptime V = SIMD[DType.float64, w]
            var relative = max(abs(a), abs(b)) * V(rtol)
            var scale = relative + V(atol)
            var regular = isfinite(scale)
            var numerator = regular.select(abs(e), abs(e) * 0.5)
            var divisor = regular.select(scale, relative * 0.5 + V(atol * 0.5))
            # Preserve zero corrections at zero scale.
            return numerator / e.eq(0).select(V(1), divisor)

    def scaled_errors(
        self, absolute_tolerance: Float64, relative_tolerance: Float64
    ) raises StepError -> List[Float64]:
        """Own all component magnitudes scaled as in error_ratio.

        Validate the tolerances before requiring a pending or accepted
        estimate. O(n) work and output. Leave the solver unchanged.
        """
        _check_tolerances(absolute_tolerance, relative_tolerance)
        _ = self.estimate()
        var values = List[Float64](length=len(self), fill=0)
        var i = 0
        comptime for w in [Self.width, 1]:
            while len(self) - i >= w:
                var lanes = self._ratios[w](
                    i, absolute_tolerance, relative_tolerance
                )
                # SAFETY: the next w elements fit in the owned result.
                values.unsafe_ptr().unsafe_store[width=w](i, lanes)
                i += w
        return values^

    def rms_error(
        self, absolute_tolerance: Float64, relative_tolerance: Float64
    ) raises StepError -> Float64:
        """Root mean square of scaled_errors, or infinity if any is infinite.

        Accumulate normalized squares in component order. Same validity
        checks as scaled_errors. O(n) work, O(width) scratch and no
        allocation. Preserve the trial and estimate.
        """
        _check_tolerances(absolute_tolerance, relative_tolerance)
        _ = self.estimate()
        var peak = Float64(0)
        var squares = Float64(0)
        var i = 0
        comptime for w in [Self.width, 1]:
            while len(self) - i >= w:
                var lanes = self._ratios[w](
                    i, absolute_tolerance, relative_tolerance
                )
                for j in range(w):
                    var x = lanes[j]
                    if not isfinite(x):
                        return x
                    if x > peak:
                        var factor = peak / x
                        squares = 1 + (squares * factor) * factor
                        peak = x
                    elif x != 0:
                        var term = x / peak
                        squares = term.fma(term, squares)
                i += w
        return peak * sqrt(min(Float64(1), squares / Float64(len(self))))

    def implicit_euler(
        mut self,
        system: Some[def(Float64, List[Float64], mut List[Float64])],
        jacobian: Some[def(Float64, List[Float64], mut List[Float64])],
        step: Float64,
        *,
        absolute_tolerance: Float64 = 1e-12,
        relative_tolerance: Float64 = 1e-10,
        max_iterations: Int = 16,
    ) raises StepError -> Int:
        """Solve backward Euler with a frozen Jacobian at the new time.

        Return k Newton corrections after a scaled residual at most
        one. Make k+1 derivative calls and one Jacobian call. Raise
        nonconvergence on exhaustion. O(n**3+k*n**2) plus callbacks.
        """
        self.reset_controller()
        self._estimated = False
        self._pending = False
        _check_tolerances(absolute_tolerance, relative_tolerance)
        if max_iterations < 1 or max_iterations >= Int.max:
            raise StepError.invalid_budget()
        var target = _next_time(self._time, step)
        var h = target - self._time
        var n = len(self)
        _evaluate[Self.width](system, 1, target, self._state, self._rhs)
        _reset(self._matrix, n * n)
        jacobian(target, self._state, self._matrix)
        var bands = _factor[Self.width](
            self._matrix, self._permutation, self._candidate, h
        )
        for i in range(n):
            self._candidate[i] = self._state[i]
            self._rhs[i] *= h
        for k in range(1, max_iterations + 1):
            _solve(
                self._matrix, self._permutation, self._rhs, self._partial, bands
            )
            for i in range(n):
                self._candidate[i] += self._partial[i]
            _evaluate[Self.width](
                system, k + 1, target, self._candidate, self._rhs
            )
            var accepted = True
            for i in range(n):
                var r = h.fma(self._rhs[i], self._state[i] - self._candidate[i])
                if not isfinite(r):
                    raise StepError.arithmetic_failure()
                self._rhs[i] = r
                if (
                    _scaled_error(
                        r,
                        self._state[i],
                        self._candidate[i],
                        absolute_tolerance,
                        relative_tolerance,
                    )
                    > 1
                ):
                    accepted = False
            if accepted:
                swap(self._candidate, self._state)
                self._time = target
                return k
        raise StepError.nonconvergence()

    def _trial_state[k: Int](mut self, weights: Array[Float64, k]):
        for i in range(len(self)):
            var value = self._state[i]
            comptime for j in range(k):
                value = weights[j].fma(self._stages[j][i], value)
            self._candidate[i] = value

    def _correct[
        k: Int
    ](
        mut self,
        system: Some[def(Float64, List[Float64], mut List[Float64])],
        bands: _Bands,
        t: Float64,
        h: Float64,
        d: Float64,
        weights: Array[Float64, k],
    ) raises StepError:
        _evaluate[Self.width](system, k + 1, t, self._candidate, self._rhs)
        for i in range(len(self)):
            var links = Float64(0)
            comptime for j in range(k):
                links = weights[j].fma(self._stages[j][i], links)
            var force = (h * d).fma(self._partial[i], self._rhs[i])
            self._rhs[i] = 0.25 * h.fma(force, links)
        _solve(
            self._matrix, self._permutation, self._rhs, self._stages[k], bands
        )

    def rosenbrock4(
        mut self,
        system: Some[def(Float64, List[Float64], mut List[Float64])],
        jacobian: Some[
            def(Float64, List[Float64], mut List[Float64], mut List[Float64])
        ],
        step: Float64,
    ) raises StepError -> Int:
        """Advance by a fourth-order Rosenbrock step with an estimate.

        Use one Jacobian at the start, one pivoted factorization and
        six solves. Return six derivative calls. O(n**3) work plus
        callbacks. This fixed step does not enforce a tolerance.
        """
        var calls = self.rosenbrock_trial(system, jacobian, step)
        self.accept()
        return calls

    def rosenbrock_trial(
        mut self,
        system: Some[def(Float64, List[Float64], mut List[Float64])],
        jacobian: Some[
            def(Float64, List[Float64], mut List[Float64], mut List[Float64])
        ],
        step: Float64,
    ) raises StepError -> Int:
        """Solve all six stages without changing accepted state or time.

        Replace any trial or estimate even on failure. Require finite
        nonzero step and a distinct finite endpoint. Callback effects
        persist. On success return six derivative calls and permit
        inspection, acceptance or replacement. O(n**3) work plus
        callbacks and O(n**2) storage including the pivoted LU.
        """
        self.reset_controller()
        return self._rosenbrock_trial(system, jacobian, step)

    def _rosenbrock_trial(
        mut self,
        system: Some[def(Float64, List[Float64], mut List[Float64])],
        jacobian: Some[
            def(Float64, List[Float64], mut List[Float64], mut List[Float64])
        ],
        step: Float64,
    ) raises StepError -> Int:
        self._estimated = False
        self._pending = False
        var target = _next_time(self._time, step)
        var h = target - self._time
        var n = len(self)
        _evaluate[Self.width](system, 1, self._time, self._state, self._rhs)
        _reset(self._matrix, n * n)
        _reset(self._partial, n)
        jacobian(self._time, self._state, self._matrix, self._partial)
        if len(self._partial) != n or not _all_finite[Self.width](
            self._partial
        ):
            raise StepError.invalid_jacobian()
        # Multiply each system by h/4. Use I-hJ/4 for every row and
        # never form 4/h, which can overflow on a small finite step.
        var bands = _factor[Self.width](
            self._matrix, self._permutation, self._candidate, h * 0.25
        )
        for i in range(n):
            self._rhs[i] = (h * 0.25) * (h * 0.25).fma(
                self._partial[i], self._rhs[i]
            )
        _solve(
            self._matrix, self._permutation, self._rhs, self._stages[0], bands
        )

        # Fourth-order Rosenbrock tableau. Each a row forms a state
        # from earlier corrections. Each c row couples the solves.
        var a2: Array[Float64, 1] = [1.544]
        var c2: Array[Float64, 1] = [-5.6688]
        self._trial_state(a2)
        self._correct(system, bands, self._time + h * 0.386, h, -0.1043, c2)

        var a3: Array[Float64, 2] = [0.9466785280815826, 0.2557011698983284]
        var c3: Array[Float64, 2] = [-2.430093356833875, -0.2063599157091915]
        self._trial_state(a3)
        self._correct(system, bands, self._time + h * 0.21, h, 0.1035, c3)

        var a4: Array[Float64, 3] = [
            3.314825187068521,
            2.896124015972201,
            0.9986419139977817,
        ]
        var c4: Array[Float64, 3] = [
            -0.1073529058151375,
            -9.594562251023355,
            -20.47028614809616,
        ]
        self._trial_state(a4)
        # Advance time as an extra component with derivative 1.
        # Its fourth increment is h * (-0.0362). The positive sign
        # in the reference default breaks order on forced systems.
        self._correct(
            system, bands, self._time + h * 0.63, h, -0.03620000000000023, c4
        )

        var a5: Array[Float64, 4] = [
            1.221224509226641,
            6.019134481288629,
            12.53708332932087,
            -0.687886036105895,
        ]
        var c5: Array[Float64, 4] = [
            7.496443313967647,
            -10.24680431464352,
            -33.99990352819905,
            11.7089089320616,
        ]
        self._trial_state(a5)
        self._correct(system, bands, target, h, 0, c5)

        for i in range(n):
            self._candidate[i] += self._stages[4][i]
        var c6: Array[Float64, 5] = [
            8.083246795921522,
            -7.981132988064893,
            -31.52159432874371,
            16.31930543123136,
            -6.058818238834054,
        ]
        self._correct(system, bands, target, h, 0, c6)
        for i in range(n):
            self._candidate[i] += self._stages[5][i]
        if not _all_finite[Self.width](self._candidate):
            raise StepError.arithmetic_failure()
        self._other_time = target
        self._estimated = True
        self._pending = True
        return 6

    def reset_controller(mut self):
        """Clear feedback in O(1), retaining endpoints, stages and any trial.

        Use when changing the differential equation or its parameters.
        Direction or tolerance changes reset the history automatically.
        """
        self._history = _RosenbrockHistory()

    def controlled_step(
        mut self,
        system: Some[def(Float64, List[Float64], mut List[Float64])],
        jacobian: Some[
            def(Float64, List[Float64], mut List[Float64], mut List[Float64])
        ],
        step: Float64,
        *,
        absolute_tolerance: Float64 = 1e-8,
        relative_tolerance: Float64 = 1e-8,
        max_retries: Int = 8,
    ) raises StepError -> ControlledStep:
        """Commit one Rosenbrock step iff its scaled RMS is at most one.

        Use the trial callback and rms_error tolerance contracts. Keep
        the system fixed across retries and reset_controller if changing
        it later. Permit 0 through Int.max//6-1 retries after the first
        trial. Each trial uses six system and one Jacobian evaluations.
        Invalidate any old estimate. On rejection keep the old state and
        time and try a shorter step until exhausted or out of distinct
        endpoints. Failures propagate without undoing callback effects.

        O(attempts*n**3) work plus callbacks, O(n**2) workspace.
        """
        self._estimated = False
        self._pending = False
        _check_tolerances(absolute_tolerance, relative_tolerance)
        if max_retries < 0 or max_retries >= Int.max // 6:
            raise StepError.invalid_budget()
        var proposal = step
        var attempts = 0
        while True:
            _ = self._rosenbrock_trial(system, jacobian, proposal)
            attempts += 1
            var h = self._other_time - self._time
            var ratio = self.rms_error(absolute_tolerance, relative_tolerance)
            proposal = self._history.proposal(
                h, ratio, absolute_tolerance, relative_tolerance
            )
            if ratio <= 1:
                self.accept()
                return ControlledStep(
                    StepStatus.accepted,
                    h,
                    proposal,
                    ratio,
                    attempts,
                    6 * attempts,
                )
            proposal = _interior_step(self._time, self._other_time, h, proposal)
            self.discard()
            if proposal == 0 or attempts > max_retries:
                var status = (
                    StepStatus.resolution_limit if proposal
                    == 0 else StepStatus.exhausted
                )
                return ControlledStep(
                    status, h, proposal, ratio, attempts, 6 * attempts
                )
