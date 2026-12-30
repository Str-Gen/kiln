"""Native time integration with checked trial states. See docs/time-stepping.md."""

from std.collections import ImmSpan
from std.math import isfinite, nan, nextafter, inf, pow


union StepError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid integration inputs or a failed evaluation. Stages are one based.
    """

    case empty_state()
    case dimension_mismatch()
    case nonfinite_input()
    case invalid_step()
    case no_progress()
    case arithmetic_failure()
    case invalid_derivative(Int)
    case invalid_jacobian()
    case linear_failure()
    case nonconvergence()
    case no_trial()
    case invalid_tolerance()
    case invalid_budget()
    case no_interval()
    case outside_interval()
    case index_out_of_bounds()


enum StepStatus(Equatable, ImplicitlyCopyable, Writable):
    """Only accepted commits a new state. Exhaustion leaves a retry proposal."""

    case accepted
    case exhausted
    case resolution_limit


@fieldwise_init
struct ControlledStep(ImplicitlyCopyable):
    """Report one controlled advance or the last failed attempt.

    step is the actual signed time difference tried. next_step is
    the signed proposal, zero if no shorter distinct endpoint was found.
    error_ratio is the final scaled error, possibly infinite.
    Dopri5 uses the maximum, Rosenbrock uses the RMS.
    attempts and evaluations count all trials and system calls here.
    """

    var status: StepStatus
    var step: Float64
    var next_step: Float64
    var error_ratio: Float64
    var attempts: Int
    var evaluations: Int


def _check_tolerances(
    absolute_tolerance: Float64, relative_tolerance: Float64
) raises StepError:
    if (
        not isfinite(absolute_tolerance)
        or not isfinite(relative_tolerance)
        or absolute_tolerance < 0
        or relative_tolerance < 0
        or relative_tolerance > 1
        or (absolute_tolerance == 0 and relative_tolerance == 0)
    ):
        raise StepError.invalid_tolerance()


def _smaller(
    t: Float64, target: Float64, h: Float64, ratio: Float64
) -> Float64:
    var factor = Float64(0.2)
    if isfinite(ratio):
        factor = max(factor, Float64(0.9) * pow(ratio, Float64(-1) / 3))
    return _interior_step(t, target, h, h * factor)


def _interior_step(
    t: Float64, target: Float64, h: Float64, var proposed: Float64
) -> Float64:
    # Clamp to the interior in floating-point time. The ordinary
    # controller can round back to either endpoint.
    var endpoint = t + proposed
    if endpoint == target:
        proposed = nextafter(target, t) - t
    elif endpoint == t:
        proposed = nextafter(t, target) - t
    endpoint = t + proposed
    if endpoint == t or abs(endpoint - t) >= abs(h):
        return 0
    return proposed


def _larger(h: Float64, ratio: Float64) -> Float64:
    if ratio >= 0.5:
        return h
    var safe = max(ratio, Float64(1) / 3125)
    var proposed = h * (Float64(0.9) * pow(safe, Float64(-1) / 5))
    return proposed if isfinite(proposed) else h


def _rate_term(relative: Float64, dt: Float64, rate: Float64) -> Float64:
    # Pair extremes so a very small coefficient can compensate a
    # large time or derivative before the last multiplication.
    var small = min(relative, dt)
    var large = max(relative, dt)
    if rate < small:
        return (large * rate) * small
    if rate > large:
        return (small * rate) * large
    return (small * large) * rate


def _next_time(t: Float64, h: Float64) raises StepError -> Float64:
    if h == 0 or not isfinite(h):
        raise StepError.invalid_step()
    var target = t + h
    if target == t:
        raise StepError.no_progress()
    if not isfinite(target) or not isfinite(target - t):
        raise StepError.arithmetic_failure()
    return target


def _initial(data: ImmSpan[Float64, _]) raises StepError -> List[Float64]:
    if len(data) == 0:
        raise StepError.empty_state()
    var result = List[Float64](capacity=len(data))
    for value in data:
        if not isfinite(value):
            raise StepError.nonfinite_input()
        result.append(value)
    return result^


def _all_finite[width: Int](values: List[Float64]) -> Bool:
    var i = 0
    comptime if width > 1:
        # SAFETY: the loop bound restricts loads to full blocks.
        while i <= len(values) - width:
            if not isfinite(
                values.unsafe_ptr().unsafe_load[width=width](i)
            ).reduce_and():
                return False
            i += width
    while i < len(values):
        if not isfinite(values[i]):
            return False
        i += 1
    return True


def _evaluate[
    width: Int = 1
](
    system: Some[def(Float64, List[Float64], mut List[Float64])],
    stage: Int,
    t: Float64,
    y: List[Float64],
    mut dy: List[Float64],
) raises StepError:
    # A previous failing callback may have changed the buffer length.
    if len(dy) != len(y):
        dy = List[Float64](length=len(y), fill=0)
    var i = 0
    comptime if width > 1:
        var unset = SIMD[DType.float64, width](nan[.float64]())
        # SAFETY: both lists have equal length. Only full blocks are
        # accessed here and all pointers expire before the callback.
        while i <= len(y) - width:
            if not isfinite(
                y.unsafe_ptr().unsafe_load[width=width](i)
            ).reduce_and():
                raise StepError.arithmetic_failure()
            dy.unsafe_ptr().unsafe_store[width=width](i, unset)
            i += width
    while i < len(y):
        if not isfinite(y[i]):
            raise StepError.arithmetic_failure()
        dy[i] = nan[.float64]()
        i += 1
    system(t, y, dy)
    if len(dy) != len(y):
        raise StepError.invalid_derivative(stage)
    if not _all_finite[width](dy):
        raise StepError.invalid_derivative(stage)


struct Dopri5(Copyable, Movable, Sized):
    """Embedded Dormand–Prince 5(4) steps for a nonempty binary64 system.

    Own the accepted state and reusable stage, trial and error buffers.
    Copies are independent and cost O(n). Moves cost O(1). Read-only
    spans borrow the solver until its next mutation, move or destruction.
    """

    var _time: Float64
    var _previous: Float64
    var _has_interval: Bool
    var _state: List[Float64]
    var _target: Float64
    var _candidate: List[Float64]
    var _estimate: List[Float64]
    var _k1: List[Float64]
    var _k2: List[Float64]
    var _k3: List[Float64]
    var _k4: List[Float64]
    var _k5: List[Float64]
    var _k6: List[Float64]
    var _k7: List[Float64]
    var _pending: Bool
    var _ready: Bool

    def __init__(
        out self, time: Float64, state: ImmSpan[Float64, _]
    ) raises StepError:
        """Copy finite initial data. Require a finite clock. O(n) time and space.
        """
        if not isfinite(time):
            raise StepError.nonfinite_input()
        self._time = time
        self._previous = time
        self._has_interval = False
        self._state = _initial(state)
        self._target = time
        self._candidate = List[Float64](length=len(state), fill=0)
        self._estimate = List[Float64](length=len(state), fill=0)
        self._k1 = List[Float64](length=len(state), fill=0)
        self._k2 = List[Float64](length=len(state), fill=0)
        self._k3 = List[Float64](length=len(state), fill=0)
        self._k4 = List[Float64](length=len(state), fill=0)
        self._k5 = List[Float64](length=len(state), fill=0)
        self._k6 = List[Float64](length=len(state), fill=0)
        self._k7 = List[Float64](length=len(state), fill=0)
        self._pending = False
        self._ready = False

    def __len__(self) -> Int:
        """Return the state dimension in O(1)."""
        return len(self._state)

    def time(self) -> Float64:
        """Return the accepted clock in O(1)."""
        return self._time

    def state(self) -> ImmSpan[Float64, origin_of(self._state[0])]:
        """Borrow the accepted state in O(1)."""
        return self._state[:]

    def _require_trial(self) raises StepError:
        if not self._pending:
            raise StepError.no_trial()

    def trial_time(self) raises StepError -> Float64:
        """Return a successful pending trial's endpoint or raise no_trial. O(1).
        """
        self._require_trial()
        return self._target

    def trial_state(
        self,
    ) raises StepError -> ImmSpan[Float64, origin_of(self._candidate[0])]:
        """Borrow the pending fifth-order solution or raise no_trial. O(1)."""
        self._require_trial()
        return self._candidate[:]

    def estimate(
        self,
    ) raises StepError -> ImmSpan[Float64, origin_of(self._estimate[0])]:
        """Borrow the pending fifth minus fourth order estimates in O(1).

        Raise no_trial if none is pending. This is a local indicator,
        not a bound on either the local or the accumulated error.
        """
        self._require_trial()
        return self._estimate[:]

    def trial(
        mut self,
        system: Some[def(Float64, List[Float64], mut List[Float64])],
        step: Float64,
        *,
        reuse_derivative: Bool = False,
    ) raises StepError -> Int:
        """Replace the pending trial without changing the accepted time or state.

        Invalidate the previous interval before checking the step.
        Require a finite nonzero signed step and a distinct finite clock
        endpoint. Integrate over the representable endpoint difference.
        The borrowed system(t,y,dy) must fill every dy entry with a finite
        derivative without resizing. Its effects persist on failure. Set
        reuse_derivative only for an unchanged system at the same state.
        Return the number of calls (seven, six on a cache hit). Reject
        nonfinite stages, estimates or outputs with no pending trial.
        O(n) work plus calls, O(1) scratch beyond the owned buffers.
        """
        self._has_interval = False
        self._pending = False
        return self._trial_at(
            system, _next_time(self._time, step), reuse_derivative
        )

    def _trial_at(
        mut self,
        system: Some[def(Float64, List[Float64], mut List[Float64])],
        target: Float64,
        reuse_derivative: Bool,
    ) raises StepError -> Int:
        # The caller supplies a finite distinct endpoint with finite
        # difference. A clipped endpoint may differ from t + (end - t).
        self._target = target
        var h = self._target - self._time
        var reuse = reuse_derivative and self._ready
        if not reuse:
            self._ready = False
            _evaluate(system, 1, self._time, self._state, self._k1)
            self._ready = True

        # Each row of the tableau sums to its node. Use differences
        # from k1 so constant derivatives have no embedded residual.
        for i in range(len(self)):
            self._candidate[i] = h.fma(self._k1[i] / 5, self._state[i])
        _evaluate(
            system,
            2,
            h.fma(Float64(1) / 5, self._time),
            self._candidate,
            self._k2,
        )
        for i in range(len(self)):
            var k = self._k1[i]
            var slope = (Float64(3) / 10) * k + (Float64(9) / 40) * (
                self._k2[i] - k
            )
            self._candidate[i] = h.fma(slope, self._state[i])
        _evaluate(
            system,
            3,
            h.fma(Float64(3) / 10, self._time),
            self._candidate,
            self._k3,
        )
        for i in range(len(self)):
            var k = self._k1[i]
            var slope = (
                (Float64(4) / 5) * k
                - (Float64(56) / 15) * (self._k2[i] - k)
                + (Float64(32) / 9) * (self._k3[i] - k)
            )
            self._candidate[i] = h.fma(slope, self._state[i])
        _evaluate(
            system,
            4,
            h.fma(Float64(4) / 5, self._time),
            self._candidate,
            self._k4,
        )
        for i in range(len(self)):
            var k = self._k1[i]
            var slope = (
                (Float64(8) / 9) * k
                - (Float64(25360) / 2187) * (self._k2[i] - k)
                + (Float64(64448) / 6561) * (self._k3[i] - k)
                - (Float64(212) / 729) * (self._k4[i] - k)
            )
            self._candidate[i] = h.fma(slope, self._state[i])
        _evaluate(
            system,
            5,
            h.fma(Float64(8) / 9, self._time),
            self._candidate,
            self._k5,
        )
        for i in range(len(self)):
            var k = self._k1[i]
            var slope = (
                k
                - (Float64(355) / 33) * (self._k2[i] - k)
                + (Float64(46732) / 5247) * (self._k3[i] - k)
                + (Float64(49) / 176) * (self._k4[i] - k)
                - (Float64(5103) / 18656) * (self._k5[i] - k)
            )
            self._candidate[i] = h.fma(slope, self._state[i])
        _evaluate(system, 6, self._target, self._candidate, self._k6)
        for i in range(len(self)):
            var k = self._k1[i]
            var slope = (
                k
                + (Float64(500) / 1113) * (self._k3[i] - k)
                + (Float64(125) / 192) * (self._k4[i] - k)
                - (Float64(2187) / 6784) * (self._k5[i] - k)
                + (Float64(11) / 84) * (self._k6[i] - k)
            )
            self._candidate[i] = h.fma(slope, self._state[i])
        _evaluate(system, 7, self._target, self._candidate, self._k7)
        for i in range(len(self)):
            var k = self._k1[i]
            var err = (
                (Float64(500) / 1113 - Float64(7571) / 16695)
                * (self._k3[i] - k)
                + (Float64(125) / 192 - Float64(393) / 640) * (self._k4[i] - k)
                + (Float64(92097) / 339200 - Float64(2187) / 6784)
                * (self._k5[i] - k)
                + (Float64(11) / 84 - Float64(187) / 2100) * (self._k6[i] - k)
                - (self._k7[i] - k) / 40
            )
            self._estimate[i] = h * err
            if not isfinite(self._estimate[i]):
                raise StepError.arithmetic_failure()
        self._pending = True
        return 6 if reuse else 7

    def accept(mut self) raises StepError:
        """Commit a pending trial unconditionally and cache its endpoint slope.

        O(1) swaps. Raise no_trial without changes unless a trial is pending.
        """
        self._require_trial()
        self._commit_trial()

    def _commit_trial(mut self):
        swap(self._state, self._candidate)
        swap(self._k1, self._k7)
        self._previous = self._time
        self._time = self._target
        self._has_interval = True
        self._pending = False
        self._ready = True

    def _ratio(
        self, h: Float64, absolute: Float64, relative: Float64
    ) raises StepError -> Float64:
        var ratio = Float64(0)
        for i in range(len(self)):
            var error = abs(self._estimate[i])
            if not error:
                continue
            var scale = (
                absolute
                + relative * abs(self._state[i])
                + _rate_term(relative, abs(h), abs(self._k1[i]))
            )
            if not isfinite(scale):
                raise StepError.arithmetic_failure()
            if scale == 0:
                return inf[.float64]()
            ratio = max(ratio, error / scale)
        return ratio

    def controlled_step(
        mut self,
        system: Some[def(Float64, List[Float64], mut List[Float64])],
        step: Float64,
        *,
        absolute_tolerance: Float64 = 1e-8,
        relative_tolerance: Float64 = 1e-8,
        max_retries: Int = 8,
        reuse_derivative: Bool = False,
    ) raises StepError -> ControlledStep:
        """Try one signed step and at most max_retries shorter attempts.

        Clear any pending trial and interval. Require finite nonnegative tolerances,
        at least one positive and relative at most one. Require a retry
        count in 0..Int.max//7-1. See trial for step and callback rules.
        The system must stay unchanged over retries, which reuse k1.
        Reuse across calls also requires explicit reuse_derivative=True.

        Commit iff the maximum absolute embedded error divided by
        atol+rtol*(abs(state)+abs(h*initial derivative)) is at most
        one. Count zero over zero as zero. Preserve the accepted time
        and state on exhaustion, resolution limit or error. System
        effects persist. O(attempts*n) work plus at most 7 calls per
        attempt and O(1) scratch beyond the solver.
        """
        self._has_interval = False
        self._pending = False
        _check_tolerances(absolute_tolerance, relative_tolerance)
        if max_retries < 0 or max_retries >= Int.max // 7:
            raise StepError.invalid_budget()
        var proposal = step
        var attempted = 0
        var calls = 0
        while True:
            var result = self._controlled_at(
                system,
                _next_time(self._time, proposal),
                absolute_tolerance,
                relative_tolerance,
                attempted > 0 or reuse_derivative,
            )
            attempted += 1
            calls += result.evaluations
            if result.status != StepStatus.exhausted or attempted > max_retries:
                result.attempts = attempted
                result.evaluations = calls
                return result
            proposal = result.next_step

    def _controlled_at(
        mut self,
        system: Some[def(Float64, List[Float64], mut List[Float64])],
        target: Float64,
        absolute: Float64,
        relative: Float64,
        reuse_derivative: Bool,
    ) raises StepError -> ControlledStep:
        # One trial, also used by drivers with a shared attempt budget.
        self._has_interval = False
        self._pending = False
        var calls = self._trial_at(system, target, reuse_derivative)
        self._pending = False
        var h = target - self._time
        var ratio = self._ratio(h, absolute, relative)
        if ratio <= 1:
            self._commit_trial()
            return ControlledStep(
                StepStatus.accepted, h, _larger(h, ratio), ratio, 1, calls
            )
        var proposal = _smaller(self._time, target, h, ratio)
        var status = (
            StepStatus.resolution_limit if proposal
            == 0 else StepStatus.exhausted
        )
        return ControlledStep(status, h, proposal, ratio, 1, calls)


struct DenseStep(Copyable, Movable, Sized):
    """Owned Dormand–Prince continuous extension over one accepted step.

    Take the snapshot before the solver starts its next trial. It remains
    independent of the solver and callback. Copy O(n), move O(1).
    """

    var _start: Float64
    var _end: Float64
    var _left: List[Float64]
    var _right: List[Float64]
    var _first: List[Float64]
    var _last: List[Float64]
    var _constant: List[Float64]
    var _linear: List[Float64]

    def __init__(out self, solver: Dopri5) raises StepError:
        """Copy the current accepted interval in O(n) work and space.

        Raise no_interval before acceptance or after starting another
        trial or controlled step. Reject nonfinite coefficients. Do not
        mutate the solver or evaluate the differential equation.
        """
        if not solver._has_interval:
            raise StepError.no_interval()
        # Acceptance swaps the old state and start derivative into
        # the candidate and k7 slots. Stages 3 through 6 are unchanged.
        var constant = List[Float64](capacity=len(solver))
        var linear = List[Float64](capacity=len(solver))
        for i in range(len(solver)):
            var k = solver._k7[i]
            var d3 = solver._k3[i] - k
            var d4 = solver._k4[i] - k
            var d5 = solver._k5[i] - k
            var d6 = solver._k6[i] - k
            var d7 = solver._k1[i] - k
            # The correction to endpoint Hermite interpolation is
            # h * theta^2 * (1-theta)^2 * (a + theta*b).
            var a = (
                (Float64(100 * 882725551) / 32700410799) * d3
                - (Float64(25 * 443332067) / 1880347072) * d4
                + (Float64(32805 * 23143187) / 199316789632) * d5
                - (Float64(55 * 29972135) / 822651844) * d6
                + (Float64(10 * 7414447) / 29380423) * d7
            )
            var b = (
                -(Float64(100 * 15701508) / 32700410799) * d3
                + (Float64(25 * 31403016) / 1880347072) * d4
                - (Float64(32805 * 3489224) / 199316789632) * d5
                + (Float64(55 * 7076736) / 822651844) * d6
                - (Float64(10 * 829305) / 29380423) * d7
            )
            if not isfinite(a) or not isfinite(b):
                raise StepError.arithmetic_failure()
            constant.append(a)
            linear.append(b)
        self._start = solver._previous
        self._end = solver._time
        self._left = solver._candidate.copy()
        self._right = solver._state.copy()
        self._first = solver._k7.copy()
        self._last = solver._k1.copy()
        self._constant = constant^
        self._linear = linear^

    def __len__(self) -> Int:
        """Return the state dimension in O(1)."""
        return len(self._left)

    def start_time(self) -> Float64:
        """Return the earlier solver state time in O(1), possibly larger."""
        return self._start

    def end_time(self) -> Float64:
        """Return the newly accepted clock in O(1)."""
        return self._end

    def _check(self, t: Float64) raises StepError:
        if (
            not isfinite(t)
            or t < min(self._start, self._end)
            or t > max(self._start, self._end)
        ):
            raise StepError.outside_interval()

    def _interpolate(self, t: Float64, i: Int) raises StepError -> Float64:
        if t == self._start:
            return self._left[i]
        if t == self._end:
            return self._right[i]
        return self._interior[1](t, i)

    @inline(.always)
    def _interior[
        width: Int
    ](self, t: Float64, i: Int) raises StepError -> SIMD[DType.float64, width]:
        # SAFETY: the caller checked the time and either a single index
        # or a full group. All six lists have the same fixed length.
        comptime V = SIMD[DType.float64, width]
        var h = self._end - self._start
        var u = (t - self._start) / h
        var v = (self._end - t) / h
        # Blend from the nearer endpoint. If the difference overflows,
        # form the convex combination directly in those lanes.
        var left = self._left.unsafe_ptr().unsafe_load[width=width](i)
        var right = self._right.unsafe_ptr().unsafe_load[width=width](i)
        var x = min(u, v)
        var w = V(x * x * (3 - 2 * x))
        var start = left if u <= v else right
        var finish = right if u <= v else left
        var delta = finish - start
        var base = isfinite(delta).select(
            w.fma(delta, start), (1 - w) * start + w * finish
        )
        var d = (t - self._start) * v * v
        var b = (t - self._end) * u * u
        var linear = self._linear.unsafe_ptr().unsafe_load[width=width](i)
        var constant = self._constant.unsafe_ptr().unsafe_load[width=width](i)
        var correction = linear.fma(V(u), constant)
        # At the midpoint combine equal slopes before multiplying.
        var first = self._first.unsafe_ptr().unsafe_load[width=width](i)
        var last = self._last.unsafe_ptr().unsafe_load[width=width](i)
        var tangent = first.eq(last).select(
            first * V(d + b), first.fma(V(d), last * V(b))
        )
        var value = base + correction.fma(V(d * u), tangent)
        if not isfinite(value).reduce_and():
            raise StepError.arithmetic_failure()
        return value

    def _sample[
        width: Int
    ](self, t: Float64, mut result: List[Float64]) raises StepError:
        # Dense drivers only call this for interior times. Reuse the
        # output storage after each observer releases its borrow.
        self._check(t)
        if len(result) != len(self):
            result.resize(len(self), fill=0)
        var i = 0
        comptime if width > 1:
            while i <= len(self) - width:
                var lanes = self._interior[width](t, i)
                # SAFETY: these components all fit in the resized list.
                result.unsafe_ptr().unsafe_store[width=width](i, lanes)
                i += width
        while i < len(self):
            result[i] = self._interior[1](t, i)
            i += 1

    def component(self, t: Float64, index: Int) raises StepError -> Float64:
        """Read a single component in O(1) from the closed interval.

        Require 0<=index<len(self) and finite in-range t. Endpoints
        return the stored bits. Raise on nonfinite arithmetic.
        """
        if index < 0 or index >= len(self):
            raise StepError.index_out_of_bounds()
        self._check(t)
        return self._interpolate(t, index)

    def value(self, t: Float64) raises StepError -> List[Float64]:
        """Evaluate every component at a finite closed-interval time.

        Return an owned vector in O(n) time and space. Same arithmetic
        and endpoint policy as component. No extrapolation or mutation.
        """
        self._check(t)
        var result = List[Float64](capacity=len(self))
        for i in range(len(self)):
            result.append(self._interpolate(t, i))
        return result^


def _kick(v: Float64, h: Float64, a: Float64) -> Float64:
    # Halve the larger magnitude to keep tiny nonzero steps usable.
    if abs(h) >= abs(a):
        return (h / 2).fma(a, v)
    return (a / 2).fma(h, v)


struct VelocityVerlet(Copyable, Movable, Sized):
    """Fixed-step integration of q''=a(t,q), independent of velocity.

    Own the two state vectors, acceleration and three work vectors.
    Copy O(n), move O(1). Read-only spans borrow the state until
    the next advance, move or destruction.
    """

    var _epoch: Float64
    var _tick: Int
    var _time: Float64
    var _h: Float64
    var _position: List[Float64]
    var _velocity: List[Float64]
    var _acceleration: List[Float64]
    var _next_q: List[Float64]
    var _next_v: List[Float64]
    var _next_a: List[Float64]
    var _ready: Bool

    def __init__(
        out self,
        time: Float64,
        position: ImmSpan[Float64, _],
        velocity: ImmSpan[Float64, _],
        step: Float64,
    ) raises StepError:
        """Copy equal nonempty finite vectors. O(n) time and space.

        Require finite initial time and finite nonzero signed step.
        No force evaluation is needed during construction.
        """
        if not isfinite(time):
            raise StepError.nonfinite_input()
        if not isfinite(step) or step == 0:
            raise StepError.invalid_step()
        if len(position) != len(velocity):
            raise StepError.dimension_mismatch()
        self._position = _initial(position)
        self._velocity = _initial(velocity)
        self._epoch = time
        self._time = time
        self._tick = 0
        self._h = step
        self._acceleration = List[Float64](length=len(position), fill=0)
        self._next_q = List[Float64](length=len(position), fill=0)
        self._next_v = List[Float64](length=len(position), fill=0)
        self._next_a = List[Float64](length=len(position), fill=0)
        self._ready = False

    def __len__(self) -> Int:
        """Return the number of coordinates in O(1)."""
        return len(self._position)

    def time(self) -> Float64:
        """Return the current clock in O(1)."""
        return self._time

    def step_size(self) -> Float64:
        """Return the fixed signed step in O(1)."""
        return self._h

    def position(self) -> ImmSpan[Float64, origin_of(self._position[0])]:
        """Borrow the position vector in O(1)."""
        return self._position[:]

    def velocity(self) -> ImmSpan[Float64, origin_of(self._velocity[0])]:
        """Borrow the velocity vector in O(1)."""
        return self._velocity[:]

    def advance(
        mut self,
        acceleration: Some[def(Float64, List[Float64], mut List[Float64])],
        *,
        backward: Bool = False,
        reuse_acceleration: Bool = False,
    ) raises StepError -> Int:
        """Take one fixed step, negating it for backward travel.

        Require a pure acceleration(t,q,output) law independent of velocity.
        Fill all output entries with finite values without resizing. Enable
        reuse only if the law is unchanged since the last successful step.
        Return the number of evaluations, two or one on a cache hit.
        Compute clocks from the initial epoch and signed tick in [-2^53,
        2^53]. Reject stalled or nonfinite clocks and nonfinite arithmetic.
        Commit time and state only on success. A failure invalidates the
        cache. Callback effects persist. O(n) plus calls, O(1) scratch
        beyond the owned buffers.
        """
        var reuse = self._ready and reuse_acceleration
        self._ready = False
        var tick = self._tick + (-1 if backward else 1)
        if abs(tick) > (1 << 53):
            raise StepError.no_progress()
        var t = Float64(tick).fma(self._h, self._epoch) if tick else self._epoch
        if not isfinite(t):
            raise StepError.arithmetic_failure()
        if t == self._time:
            raise StepError.no_progress()
        if not reuse:
            _evaluate(
                acceleration, 1, self._time, self._position, self._acceleration
            )
        var h = -self._h if backward else self._h
        for i in range(len(self)):
            var half = _kick(self._velocity[i], h, self._acceleration[i])
            self._next_v[i] = half
            self._next_q[i] = h.fma(half, self._position[i])
        _evaluate(acceleration, 2, t, self._next_q, self._next_a)
        for i in range(len(self)):
            var velocity = _kick(self._next_v[i], h, self._next_a[i])
            if not isfinite(velocity):
                raise StepError.arithmetic_failure()
            self._next_v[i] = velocity
        swap(self._position, self._next_q)
        swap(self._velocity, self._next_v)
        swap(self._acceleration, self._next_a)
        self._time = t
        self._tick = tick
        self._ready = True
        return 1 if reuse else 2
