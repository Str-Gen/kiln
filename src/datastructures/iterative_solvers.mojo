"""Checked scalar sparse iterations. See docs/iterative-solvers.md."""

from std.collections import ImmSpan
from std.math import isfinite, hypot
from .sparse_matrix import CSRMatrix
from .numerical_stability import scaled_norm


union IterationError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid solver inputs or unrepresentable vector arithmetic."""

    case invalid_shape()
    case invalid_budget()
    case invalid_tolerance()
    case asymmetric()
    case nonfinite_input()
    case arithmetic_failure()
    case zero_diagonal(Int)
    case nonpositive_diagonal(Int)
    case zero_initial()


enum IterationStatus(Equatable, ImplicitlyCopyable, Writable):
    """Reason the iteration stopped. For power estimates also check the evidence.
    """

    case converged
    case iteration_limit
    case nonpositive_curvature
    case breakdown
    case stagnated
    case ambiguous
    case non_dominant


@fieldwise_init
struct IterationResult(Copyable, Movable):
    """Owned iterate, initial and per-step true residual norms, and status.

    Copies are independent. Treat both lists as read-only for diagnostics.
    """

    var solution: List[Float64]
    var residuals: List[Float64]
    var status: IterationStatus

    def iterations(self) -> Int:
        """Return the number of completed updates in O(1)."""
        return len(self.residuals) - 1


def _finite(x: ImmSpan[Float64, _]) raises IterationError:
    for v in x:
        if not isfinite(v):
            raise IterationError.nonfinite_input()


def _multiply(
    a: CSRMatrix, x: ImmSpan[Float64, _], mut y: List[Float64]
) raises IterationError:
    var offsets = a.row_offsets()
    var cols = a.column_indices()
    var values = a.values()
    for i in range(a.rows()):
        var total = Float64(0)
        for k in range(offsets[i], offsets[i + 1]):
            total = values[k].fma(x[cols[k]], total)
        if not isfinite(total):
            raise IterationError.arithmetic_failure()
        y[i] = total


def csr_matvec(
    a: CSRMatrix, x: ImmSpan[Float64, _]
) raises IterationError -> List[Float64]:
    """Return one owned Float64 per row, zero for empty rows.

    Require one finite value per column. Reject nonfinite results.
    Borrow without mutation. O(1+rows+columns+nnz) time, O(1) scratch.
    """
    if len(x) != a.cols():
        raise IterationError.invalid_shape()
    _finite(x)
    var y = List[Float64](length=a.rows(), fill=0)
    _multiply(a, x, y)
    return y^


def _symmetric(a: CSRMatrix) raises IterationError:
    # Each incoming edge must consume the next outgoing edge in reverse.
    var offsets = a.row_offsets()
    var cols = a.column_indices()
    var values = a.values()
    var cursor = List[Int](capacity=a.rows())
    for i in range(a.rows()):
        cursor.append(offsets[i])
    for i in range(a.rows()):
        for k in range(offsets[i], offsets[i + 1]):
            var j = cols[k]
            var t = cursor[j]
            if t == offsets[j + 1] or cols[t] != i or values[t] != values[k]:
                raise IterationError.asymmetric()
            cursor[j] += 1


def _norm(x: ImmSpan[Float64, _]) raises IterationError -> Float64:
    try:
        return scaled_norm(x)
    except:
        raise IterationError.arithmetic_failure()


def _check_limits(
    limit: Int, atol: Float64, rtol: Float64
) raises IterationError:
    if limit < 0 or limit >= Int.max // 8:
        raise IterationError.invalid_budget()
    if not isfinite(atol) or not isfinite(rtol) or atol < 0 or rtol < 0:
        raise IterationError.invalid_tolerance()


def _check_system(
    a: CSRMatrix,
    rhs: ImmSpan[Float64, _],
    initial: ImmSpan[Float64, _],
    limit: Int,
    atol: Float64,
    rtol: Float64,
) raises IterationError -> Float64:
    var n = a.rows()
    if a.cols() != n or len(rhs) != n or len(initial) != n:
        raise IterationError.invalid_shape()
    _check_limits(limit, atol, rtol)
    _finite(initial)
    _finite(rhs)
    if rtol == 0:
        return atol
    var relative = rtol * _norm(rhs)
    if not isfinite(relative):
        raise IterationError.arithmetic_failure()
    return max(atol, relative)


def _residual(
    a: CSRMatrix,
    rhs: ImmSpan[Float64, _],
    x: ImmSpan[Float64, _],
    mut residual: List[Float64],
) raises IterationError -> Float64:
    _multiply(a, x, residual)
    for i in range(len(rhs)):
        residual[i] = rhs[i] - residual[i]
    return _norm(residual)


def _dot(x: ImmSpan[Float64, _], y: ImmSpan[Float64, _]) -> Float64:
    var s = Float64(0)
    for i in range(len(x)):
        s = x[i].fma(y[i], s)
    return s


def _owned(x: ImmSpan[Float64, _]) -> List[Float64]:
    var data = List[Float64](capacity=len(x))
    for value in x:
        data.append(value)
    return data^


struct JacobiPreconditioner(Copyable, Movable):
    """Owned diagonal scaling. Copies own independent O(n) storage."""

    var _diagonal: List[Float64]
    var _identity: Bool

    def __init__(out self):
        """Construct the default identity for any vector length in O(1)."""
        self._diagonal = List[Float64]()
        self._identity = True

    def __init__(out self, a: CSRMatrix) raises IterationError:
        """Copy the diagonal of a square CSR matrix, including order zero.

        Reject the first missing or zero diagonal by index. Borrow without
        mutation. O(1+n+nnz) work, n retained values and O(1) scratch.
        """
        var n = a.rows()
        if a.cols() != n:
            raise IterationError.invalid_shape()
        var offsets = a.row_offsets()
        var cols = a.column_indices()
        var values = a.values()
        var diagonal = List[Float64](capacity=n)
        for i in range(n):
            var k = offsets[i]
            while k < offsets[i + 1] and cols[k] < i:
                k += 1
            if k == offsets[i + 1] or cols[k] != i:
                raise IterationError.zero_diagonal(i)
            diagonal.append(values[k])
        self._diagonal = diagonal^
        self._identity = False

    def _check(self, n: Int, positive: Bool) raises IterationError:
        if self._identity:
            return
        if n != len(self._diagonal):
            raise IterationError.invalid_shape()
        if positive:
            for i in range(n):
                if self._diagonal[i] <= 0:
                    raise IterationError.nonpositive_diagonal(i)

    def _divide(self, i: Int, x: Float64) raises IterationError -> Float64:
        var q = x / self._diagonal[i]
        if not isfinite(q) or (q == 0 and x != 0):
            raise IterationError.arithmetic_failure()
        return q

    def _scale(self, mut x: List[Float64]) raises IterationError:
        if not self._identity:
            for i in range(len(x)):
                x[i] = self._divide(i, x[i])

    def _project(self, mut r: List[Float64]) raises IterationError -> Float64:
        # Replace r by z in the work buffer while accumulating rᵀz.
        if self._identity:
            return _dot(r, r)
        var rho = Float64(0)
        for i in range(len(r)):
            var z = self._divide(i, r[i])
            rho = r[i].fma(z, rho)
            r[i] = z
        return rho

    def apply(
        self, x: ImmSpan[Float64, _]
    ) raises IterationError -> List[Float64]:
        """Return a fresh D⁻¹x for a finite n-vector, including empty.

        Reject shape mismatch, overflow or lost nonzero quotients. Leave
        input intact. O(n+1) work, O(1) scratch, n owned output values.
        """
        self._check(len(x), False)
        _finite(x)
        var out_values = _owned(x)
        self._scale(out_values)
        return out_values^


def conjugate_gradient(
    a: CSRMatrix,
    rhs: ImmSpan[Float64, _],
    initial: ImmSpan[Float64, _],
    *,
    max_iterations: Int,
    absolute_tolerance: Float64 = 0,
    relative_tolerance: Float64 = 1e-8,
    preconditioner: JacobiPreconditioner = JacobiPreconditioner(),
) raises IterationError -> IterationResult:
    """Solve an SPD system using the explicit unscaled Euclidean residual.

    Check exact symmetry, square shape, finite n-vectors, nonnegative
    finite tolerances and cap with room for cap+1 norms. Positive
    definiteness is a precondition. A supplied scaling must have n
    positive diagonal values. Stop at max(atol,rtol*norm(rhs)).
    Test the initial guess even for a zero cap. Empty converges at once.
    Borrow inputs unchanged. After k steps use O((k+1)(n+nnz+1)) work,
    O(n) scratch and n+k+1 owned values. See docs for breakdown cases.
    """
    var tolerance = _check_system(
        a, rhs, initial, max_iterations, absolute_tolerance, relative_tolerance
    )
    _symmetric(a)
    var n = a.rows()
    preconditioner._check(n, True)
    var x = _owned(initial)
    var r = List[Float64](length=n, fill=0)
    var history = List[Float64]()
    history.append(_residual(a, rhs, x, r))
    if history[0] <= tolerance:
        return IterationResult(x^, history^, IterationStatus.converged)
    if max_iterations == 0:
        return IterationResult(x^, history^, IterationStatus.iteration_limit)
    var rho = preconditioner._project(r)
    var p = r.copy()
    var ap = List[Float64](length=n, fill=0)
    var status = IterationStatus.iteration_limit
    for step in range(max_iterations):
        if rho <= 0 or not isfinite(rho):
            status = IterationStatus.breakdown
            break
        _multiply(a, p, ap)
        var curvature = _dot(p, ap)
        if not isfinite(curvature):
            status = IterationStatus.breakdown
            break
        if curvature <= 0:
            status = IterationStatus.nonpositive_curvature
            break
        var alpha = rho / curvature
        if alpha == 0 or not isfinite(alpha):
            status = IterationStatus.breakdown
            break
        var moved = False
        for i in range(n):
            var next_x = alpha.fma(p[i], x[i])
            if not isfinite(next_x):
                raise IterationError.arithmetic_failure()
            moved |= next_x != x[i]
            x[i] = next_x
        history.append(_residual(a, rhs, x, r))
        if history[len(history) - 1] <= tolerance:
            status = IterationStatus.converged
            break
        if not moved:
            status = IterationStatus.stagnated
            break
        if step + 1 == max_iterations:
            break
        var next_rho = preconditioner._project(r)
        var beta = next_rho / rho
        if beta <= 0 or not isfinite(beta):
            status = IterationStatus.breakdown
            break
        for i in range(n):
            p[i] = beta.fma(p[i], r[i])
            if not isfinite(p[i]):
                raise IterationError.arithmetic_failure()
        rho = next_rho
    return IterationResult(x^, history^, status)


enum _Column(Equatable, ImplicitlyCopyable):
    case extend
    case closed
    case singular


struct _GMRESWorkspace(Movable):
    """Reusable Arnoldi basis and incremental QR of the Hessenberg matrix."""

    var basis: List[Float64]
    var start: List[Float64]
    var work: List[Float64]
    var upper: List[Float64]
    var cosine: List[Float64]
    var sine: List[Float64]
    var projected: List[Float64]
    var weights: List[Float64]

    def __init__(out self, n: Int, m: Int) raises IterationError:
        # 0 < m <= n, so the same guard covers the square QR storage.
        if m > (Int.max // 8) // n:
            raise IterationError.invalid_budget()
        self.basis = List[Float64](length=m * n, fill=0)
        self.start = List[Float64](length=n, fill=0)
        self.work = List[Float64](length=n, fill=0)
        self.upper = List[Float64](length=m * m, fill=0)
        self.cosine = List[Float64](length=m, fill=0)
        self.sine = List[Float64](length=m, fill=0)
        self.projected = List[Float64](length=m + 1, fill=0)
        self.weights = List[Float64](length=m, fill=0)

    def begin(
        mut self, x: ImmSpan[Float64, _], r: ImmSpan[Float64, _], beta: Float64
    ):
        for i in range(len(x)):
            self.start[i] = x[i]
            self.basis[i] = r[i] / beta
        # The remaining projected entries are set one at a time by rotations.
        self.projected[0] = beta

    def advance(
        mut self, a: CSRMatrix, j: Int, preconditioner: JacobiPreconditioner
    ) raises IterationError -> _Column:
        var n = a.rows()
        var m = len(self.weights)
        var col = j * m
        _multiply(a, self.basis[j * n : (j + 1) * n], self.work)
        preconditioner._scale(self.work)
        var scale = _norm(self.work)
        if scale == 0:
            return _Column.singular
        for i in range(j + 1):
            self.upper[col + i] = 0
        # Two modified Gram-Schmidt passes. Retain both projections.
        for _ in range(2):
            for i in range(j + 1):
                var v = self.basis[i * n : (i + 1) * n]
                var d = _dot(v, self.work)
                self.upper[col + i] += d
                for k in range(n):
                    self.work[k] = (-d).fma(v[k], self.work[k])
        var tail = _norm(self.work)
        # Apply the previous rotations in order to this column only.
        for i in range(j):
            var x = self.upper[col + i]
            var y = self.upper[col + i + 1]
            self.upper[col + i] = self.cosine[i].fma(x, self.sine[i] * y)
            self.upper[col + i + 1] = (-self.sine[i]).fma(x, self.cosine[i] * y)
        var last = self.upper[col + j]
        var pivot = hypot(last, tail)
        var floor = Float64(32) * Float64(2.220446049250313e-16) * scale
        if not isfinite(pivot) or pivot <= floor:
            return _Column.singular
        self.cosine[j] = last / pivot
        self.sine[j] = tail / pivot
        self.upper[col + j] = pivot
        self.projected[j + 1] = -self.sine[j] * self.projected[j]
        self.projected[j] *= self.cosine[j]
        # The active upper triangle is column-major.
        for i in range(j, -1, -1):
            var t = self.projected[i]
            for k in range(i + 1, j + 1):
                t = (-self.upper[k * m + i]).fma(self.weights[k], t)
            var q = t / self.upper[i * m + i]
            if not isfinite(q) or (q == 0 and t != 0):
                return _Column.singular
            self.weights[i] = q
        if tail <= floor:
            return _Column.closed
        if j + 1 < m:
            for i in range(n):
                self.basis[(j + 1) * n + i] = self.work[i] / tail
        return _Column.extend

    def update(self, j: Int, mut x: List[Float64]) raises IterationError:
        # Always apply the whole correction to the same cycle origin.
        var n = len(x)
        for i in range(n):
            var value = self.start[i]
            for k in range(j + 1):
                value = self.weights[k].fma(self.basis[k * n + i], value)
            if not isfinite(value):
                raise IterationError.arithmetic_failure()
            x[i] = value


def gmres(
    a: CSRMatrix,
    rhs: ImmSpan[Float64, _],
    initial: ImmSpan[Float64, _],
    *,
    restart: Int,
    max_iterations: Int,
    absolute_tolerance: Float64 = 0,
    relative_tolerance: Float64 = 1e-8,
    preconditioner: JacobiPreconditioner = JacobiPreconditioner(),
) raises IterationError -> IterationResult:
    """Restarted GMRES on a finite square system, including order zero.

    Borrow matching vectors and require positive restart, nonnegative
    cap and finite nonnegative tolerances. Test the initial solution and
    each completed update against max(atol,rtol*norm(rhs)). Empty
    converges immediately. Apply any supplied n-dimensional scaling on
    the left. Return owned solution and explicit unscaled residuals.
    Let m=min(n,restart,cap). With k steps use O(n*m+m²+n) scratch,
    O(n+k+1) output and O(1+n+nnz+n*m+k*(nnz+n*m+m²)) time.
    Reject workspace size overflow. Preserve inputs on every exit.
    """
    var tolerance = _check_system(
        a, rhs, initial, max_iterations, absolute_tolerance, relative_tolerance
    )
    if restart <= 0:
        raise IterationError.invalid_budget()
    var n = a.rows()
    preconditioner._check(n, False)
    var x = _owned(initial)
    var r = List[Float64](length=n, fill=0)
    var history = List[Float64]()
    var beta = _residual(a, rhs, x, r)
    history.append(beta)
    if beta <= tolerance:
        return IterationResult(x^, history^, IterationStatus.converged)
    if max_iterations == 0:
        return IterationResult(x^, history^, IterationStatus.iteration_limit)
    var cycle = min(restart, n)
    var ws = _GMRESWorkspace(n, min(cycle, max_iterations))
    var steps = 0
    while steps < max_iterations:
        if not preconditioner._identity:
            preconditioner._scale(r)
            beta = _norm(r)
        ws.begin(x, r, beta)
        var count = min(cycle, max_iterations - steps)
        for j in range(count):
            var phase = ws.advance(a, j, preconditioner)
            if phase == _Column.singular:
                return IterationResult(x^, history^, IterationStatus.breakdown)
            ws.update(j, x)
            beta = _residual(a, rhs, x, r)
            history.append(beta)
            steps += 1
            if beta <= tolerance:
                return IterationResult(x^, history^, IterationStatus.converged)
            if phase == _Column.closed:
                return IterationResult(x^, history^, IterationStatus.breakdown)
        if count == cycle and x == ws.start:
            return IterationResult(x^, history^, IterationStatus.stagnated)
    return IterationResult(x^, history^, IterationStatus.iteration_limit)


enum PowerEvidence(Equatable, ImplicitlyCopyable, Writable):
    """What is known about the largest eigenvalue magnitude.

    Only diagonal inputs yield an exact multiplicity classification.
    A possible cycle is a numerical observation, never a proof of a tie.
    """

    case unverified
    case unique_diagonal
    case tied_diagonal
    case possible_cycle


@fieldwise_init
struct PowerEstimate(Copyable, Movable):
    """Rayleigh quotient, unit vector, residual norms and stop diagnostics.

    Copies own independent lists. Convergence tests the eigenpair residual
    only. Check evidence separately before interpreting dominance.
    """

    var eigenvalue: Float64
    var vector: List[Float64]
    var residuals: List[Float64]
    var status: IterationStatus
    var evidence: PowerEvidence

    def iterations(self) -> Int:
        """Return the number of completed updates in O(1)."""
        return len(self.residuals) - 1


def _diagonal_peak(a: CSRMatrix) -> Tuple[PowerEvidence, Float64]:
    var offsets = a.row_offsets()
    var cols = a.column_indices()
    var values = a.values()
    var peak = Float64(0)
    var count = 0
    for i in range(a.rows()):
        var d = Float64(0)
        for k in range(offsets[i], offsets[i + 1]):
            if cols[k] != i:
                return (PowerEvidence.unverified, Float64(0))
            d = abs(values[k])
        if d > peak:
            peak = d
            count = 1
        elif d == peak:
            count += 1
    if count > 1:
        return (PowerEvidence.tied_diagonal, peak)
    return (PowerEvidence.unique_diagonal, peak)


def _missed_peak(a: CSRMatrix, v: List[Float64], peak: Float64) -> Bool:
    # Called only for a diagonal matrix of positive spectral radius.
    var indices = a.column_indices()
    var values = a.values()
    for k in range(len(values)):
        if abs(values[k]) == peak and v[indices[k]] != 0:
            return False
    return True


def _unit(mut v: List[Float64]) raises IterationError -> Bool:
    # Scale before computing the length. This also handles a start whose
    # mathematical norm exceeds Float64.max or is subnormal.
    var peak = Float64(0)
    for x in v:
        peak = max(peak, abs(x))
    if peak == 0:
        return False
    for i in range(len(v)):
        v[i] /= peak
    var length = _norm(v)
    for i in range(len(v)):
        v[i] /= length
    return True


def _same_direction(x: List[Float64], y: List[Float64]) -> Bool:
    # Test the two global signs separately. Componentwise absolute values
    # would identify two different vectors of a mixed-sign cycle.
    var plus = Float64(0)
    var minus = Float64(0)
    for i in range(len(x)):
        plus = max(plus, abs(x[i] + y[i]))
        minus = max(minus, abs(x[i] - y[i]))
    return min(plus, minus) <= 32 * Float64(2.220446049250313e-16)


def power_iteration(
    a: CSRMatrix,
    initial: ImmSpan[Float64, _],
    *,
    max_iterations: Int,
    absolute_tolerance: Float64 = 0,
    relative_tolerance: Float64 = 1e-8,
) raises IterationError -> PowerEstimate:
    """Estimate a real eigenpair from one finite nonzero n-vector.

    Require nonempty square A, nonnegative finite tolerances and room for
    cap+1 norms. Borrow unchanged. Test norm(Av-λv) against the larger of
    atol and rtol*norm(Av), even for a zero cap. Reject nonfinite arithmetic.
    Convergence alone cannot certify dominance. A two-step return up to
    sign above tolerance is ambiguous. With k updates use O((k+1)(n+nnz))
    time, O(n) scratch and n+k+1 owned vector and history entries.
    """
    var n = a.rows()
    if n == 0 or n != a.cols() or len(initial) != n:
        raise IterationError.invalid_shape()
    _check_limits(max_iterations, absolute_tolerance, relative_tolerance)
    _finite(initial)
    var v = _owned(initial)
    if not _unit(v):
        raise IterationError.zero_initial()
    var (evidence, peak) = _diagonal_peak(a)
    var previous = List[Float64](length=n, fill=0)
    var action = List[Float64](length=n, fill=0)
    var error = List[Float64](length=n, fill=0)
    var history = List[Float64]()
    var status = IterationStatus.iteration_limit
    var estimate = Float64(0)
    var returned = False
    for step in range(max_iterations + 1):
        _multiply(a, v, action)
        estimate = _dot(v, action) / _dot(v, v)
        if not isfinite(estimate):
            raise IterationError.arithmetic_failure()
        for i in range(n):
            error[i] = (-estimate).fma(v[i], action[i])
        var residual = _norm(error)
        history.append(residual)
        var threshold = absolute_tolerance
        if relative_tolerance != 0:
            var relative = relative_tolerance * _norm(action)
            if not isfinite(relative):
                raise IterationError.arithmetic_failure()
            threshold = max(threshold, relative)
        if residual <= threshold:
            status = IterationStatus.converged
            if peak > 0 and _missed_peak(a, v, peak):
                status = IterationStatus.non_dominant
            break
        if returned:
            status = IterationStatus.ambiguous
            if evidence == PowerEvidence.unverified:
                evidence = PowerEvidence.possible_cycle
            break
        if step == max_iterations:
            break
        if not _unit(action):
            status = IterationStatus.breakdown
            break
        returned = step >= 1 and _same_direction(previous, action)
        swap(previous, v)
        swap(v, action)
    return PowerEstimate(estimate, v^, history^, status, evidence)
