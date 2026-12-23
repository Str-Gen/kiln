"""Direct factorizations on borrowed matrices. See docs/linear-systems.md."""

from std.collections import ImmSpan
from std.math import isfinite, sqrt
from .dense_matrix import (
    MatrixError,
    MatrixView,
    triangular_solve,
    _check_finite,
    _storage_size,
)


struct CholeskyFactorization(Copyable, Movable, Sized):
    """Owned full lower factor with zero upper triangle. Independent O(n²) copies.
    """

    var _l: List[Float64]
    var _n: Int

    def __init__(
        out self, a: MatrixView[Float64, _]
    ) raises MatrixError __accesses(imm a.origin):
        """Factor an exactly symmetric finite square matrix without mutation.

        Accept order zero. Report the first computed nonpositive diagonal
        residual by zero-based index. Reject nonfinite arithmetic and lost
        nonzero quotients. O(n³+1) work and n² stored values.
        """
        var n = a.rows()
        if n != a.cols():
            raise MatrixError.invalid_shape()
        var size = _storage_size(n, n)
        _check_finite(a)
        for i in range(n):
            for j in range(i):
                if a[i, j] != a[j, i]:
                    raise MatrixError.asymmetric()
        var l = List[Float64](length=size, fill=0)
        for i in range(n):
            for j in range(i + 1):
                var v = a[i, j]
                for k in range(j):
                    v = (-l[i * n + k]).fma(l[j * n + k], v)
                if not isfinite(v):
                    raise MatrixError.arithmetic_failure()
                if i == j:
                    if v <= 0:
                        raise MatrixError.nonpositive_pivot(i)
                    l[i * n + i] = sqrt(v)
                else:
                    var q = v / l[j * n + j]
                    if not isfinite(q) or (q == 0 and v != 0):
                        raise MatrixError.arithmetic_failure()
                    l[i * n + j] = q
        self._l = l^
        self._n = n

    def __len__(self) -> Int:
        """Return the order in O(1)."""
        return self._n

    def lower(self) -> List[Float64]:
        """Copy the row-major lower factor including upper zeros in O(n²+1)."""
        return self._l.copy()

    def solve(
        self, rhs: ImmSpan[Float64, _]
    ) raises MatrixError -> List[Float64]:
        """Solve LLᵀx=rhs in O(n²+1) work and O(n) scratch and output.

        Require n finite values. Leave inputs and factors unchanged on every
        path. Reject nonfinite solutions. Return owned storage, empty at n=0.
        """
        var l = MatrixView(Span(self._l), self._n, self._n)
        var y = triangular_solve(l, rhs)
        return triangular_solve(l.transpose(), y, upper=True)


def _reflector(
    mut data: List[Float64], m: Int, n: Int, k: Int
) raises MatrixError -> Float64:
    # Normalize before forming x[0]-beta to avoid cancellation and overflow.
    var first = k * n + k
    var peak = Float64(0)
    for i in range(k, m):
        peak = max(peak, abs(data[i * n + k]))
    if peak == 0:
        return 0
    var s = Float64(0)
    for i in range(k, m):
        var t = data[i * n + k] / peak
        s = t.fma(t, s)
    var beta = sqrt(s)
    if data[first] >= 0:
        beta = -beta
    var alpha = data[first] / peak
    var tau = 1 - alpha / beta
    data[first] = beta * peak
    if not isfinite(data[first]):
        raise MatrixError.arithmetic_failure()
    for i in range(k + 1, m):
        var idx = i * n + k
        var v = (data[idx] / peak) / (alpha - beta)
        if v == 0 and data[idx] != 0:
            raise MatrixError.arithmetic_failure()
        data[idx] = v
    return tau


def _reduce(
    mut data: List[Float64], m: Int, n: Int, k: Int, tau: Float64
) raises MatrixError:
    for j in range(k + 1, n):
        var d = data[k * n + j]
        for i in range(k + 1, m):
            d = data[i * n + k].fma(data[i * n + j], d)
        d *= tau
        data[k * n + j] -= d
        if not isfinite(data[k * n + j]):
            raise MatrixError.arithmetic_failure()
        for i in range(k + 1, m):
            var t = (-data[i * n + k]).fma(d, data[i * n + j])
            if not isfinite(t):
                raise MatrixError.arithmetic_failure()
            data[i * n + j] = t


struct QRFactorization(Copyable, Movable):
    """Owned unpivoted Householder QR, m by n with m>=n. O(mn+n+1) copy."""

    var _qr: List[Float64]
    var _tau: List[Float64]
    var _rows: Int
    var _small: Int

    def __init__(
        out self,
        a: MatrixView[Float64, _],
        *,
        tolerance: Optional[Float64] = None,
    ) raises MatrixError __accesses(imm a.origin):
        """Read a finite tall or square matrix, including zero columns.

        Mark diagonals small relative to their original column peak. Require
        tolerance in [0,1), default 8*m*epsilon capped at 0.5. No pivoting.
        Reject nonfinite arithmetic and lost nonzero reflector components.
        O(m n²+1) work, mn+n retained values and n temporary peaks.
        """
        var m = a.rows()
        var n = a.cols()
        if m < n:
            raise MatrixError.invalid_shape()
        var count = _storage_size(m, n)
        var tol = tolerance.or_else(
            min(Float64(0.5), Float64(m) * 1.7763568394002505e-15)
        )
        if not isfinite(tol) or tol < 0 or tol >= 1:
            raise MatrixError.invalid_tolerance()
        var data = List[Float64](capacity=count)
        var peaks = List[Float64](length=n, fill=0)
        if n:
            for i in range(m):
                for j in range(n):
                    var x = a[i, j]
                    if not isfinite(x):
                        raise MatrixError.nonfinite_input()
                    data.append(x)
                    peaks[j] = max(peaks[j], abs(x))
        var tau = List[Float64](capacity=n)
        var first = -1
        for k in range(n):
            var t = _reflector(data, m, n, k)
            tau.append(t)
            if first < 0 and abs(data[k * n + k]) <= tol * peaks[k]:
                first = k
            if t != 0:
                _reduce(data, m, n, k, t)
        self._rows = m
        self._qr = data^
        self._tau = tau^
        self._small = first

    def rows(self) -> Int:
        """Number of input rows, O(1)."""
        return self._rows

    def cols(self) -> Int:
        """Number of input columns, O(1)."""
        return len(self._tau)

    def first_small_diagonal(self) -> Int:
        """First flagged R diagonal index, or -1. O(1). Heuristic only."""
        return self._small

    def upper(self) -> List[Float64]:
        """Copy the leading n by n R factor, row-major, in O(n²+1)."""
        var n = self.cols()
        var r = List[Float64](length=n * n, fill=0)
        for i in range(n):
            for j in range(i, n):
                r[i * n + j] = self._qr[i * n + j]
        return r^

    def _apply(
        self, x: ImmSpan[Float64, _], transpose: Bool
    ) raises MatrixError -> List[Float64]:
        var m = self._rows
        var n = self.cols()
        if len(x) != m:
            raise MatrixError.incompatible_shapes()
        var y = List[Float64](capacity=m)
        for v in x:
            if not isfinite(v):
                raise MatrixError.nonfinite_input()
            y.append(v)
        for j in range(n):
            var k = j if transpose else n - 1 - j
            if self._tau[k] == 0:
                continue
            var d = y[k]
            for i in range(k + 1, m):
                d = self._qr[i * n + k].fma(y[i], d)
            d *= self._tau[k]
            y[k] -= d
            if not isfinite(y[k]):
                raise MatrixError.arithmetic_failure()
            for i in range(k + 1, m):
                y[i] = (-self._qr[i * n + k]).fma(d, y[i])
                if not isfinite(y[i]):
                    raise MatrixError.arithmetic_failure()
        return y^

    def apply_q(
        self, x: ImmSpan[Float64, _]
    ) raises MatrixError -> List[Float64]:
        """Copy m finite entries and apply Q. Reject overflow. O(m(n+1)+1) work.
        """
        return self._apply(x, False)

    def apply_qt(
        self, x: ImmSpan[Float64, _]
    ) raises MatrixError -> List[Float64]:
        """Copy m finite entries and apply Qᵀ. Reject overflow. O(m(n+1)+1) work.
        """
        return self._apply(x, True)

    def least_squares(
        self, rhs: ImmSpan[Float64, _]
    ) raises MatrixError -> List[Float64]:
        """Minimize ||Ax-rhs||₂ using the stored full-column-rank factors.

        Require m finite entries. Reject the first flagged diagonal as
        unstable_pivot before transformations. Propagate arithmetic failure.
        Return n owned coefficients, empty for n=0. Preserve all inputs.
        O(m(n+1)+1) work and O(m) transient space.
        """
        if len(rhs) != self._rows:
            raise MatrixError.incompatible_shapes()
        if self._small >= 0:
            raise MatrixError.unstable_pivot(self._small)
        var y = self.apply_qt(rhs)
        var n = self.cols()
        var r = MatrixView(Span(self._qr), n, n)
        return triangular_solve(r, y[:n], upper=True)


def tridiagonal_solve(
    lower: ImmSpan[Float64, _],
    diagonal: ImmSpan[Float64, _],
    upper: ImmSpan[Float64, _],
    rhs: ImmSpan[Float64, _],
) raises MatrixError -> List[Float64]:
    """Solve a finite tridiagonal system without pivoting in O(n+1) time.

    Require n diagonal and RHS elements and max(n-1,0) per off-diagonal.
    Own n outputs and n scratch values. Empty returns empty. Preserve all
    inputs on failure. Reject zero computed pivots by index and nonfinite
    arithmetic. Small nonzero pivots may give inaccurate results.
    """
    var n = len(diagonal)
    if len(rhs) != n or len(lower) != max(n - 1, 0) or len(upper) != len(lower):
        raise MatrixError.incompatible_shapes()
    var d = List[Float64](capacity=n)
    var y = List[Float64](capacity=n)
    for i in range(n):
        if not isfinite(diagonal[i]) or not isfinite(rhs[i]):
            raise MatrixError.nonfinite_input()
        if i and (not isfinite(lower[i - 1]) or not isfinite(upper[i - 1])):
            raise MatrixError.nonfinite_input()
        d.append(diagonal[i])
        y.append(rhs[i])
    for i in range(n):
        if i:
            var q = lower[i - 1] / d[i - 1]
            if not isfinite(q) or (q == 0 and lower[i - 1] != 0):
                raise MatrixError.arithmetic_failure()
            d[i] = (-q).fma(upper[i - 1], d[i])
            y[i] = (-q).fma(y[i - 1], y[i])
            if not isfinite(d[i]) or not isfinite(y[i]):
                raise MatrixError.arithmetic_failure()
        if d[i] == 0:
            raise MatrixError.singular_pivot(i)
    for i in range(n - 1, -1, -1):
        if i + 1 < n:
            y[i] = (-upper[i]).fma(y[i + 1], y[i])
        y[i] /= d[i]
        if not isfinite(y[i]):
            raise MatrixError.arithmetic_failure()
    return y^
