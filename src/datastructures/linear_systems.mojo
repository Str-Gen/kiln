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
