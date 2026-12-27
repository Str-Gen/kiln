"""Packed triangular systems and multiple right-hand sides."""
from std.collections import ImmSpan
from std.math import isfinite
from .dense_matrix import MatrixError
from .packed_matrix import _count, _width


struct TriangularMatrix[upper: Bool = False, unit_diagonal: Bool = False](
    Copyable, Movable
):
    """Own the selected Float64 triangle in contiguous row order.

    Store only active cells, omitting implicit unit diagonals. Copies own
    independent storage. Construction and copying cost O(1+stored_count)
    time and space. Access, update and move are constant time.
    """

    var _n: Int
    var _data: List[Float64]

    def __init__(out self, n: Int) raises MatrixError:
        """Initialize stored cells to zero and check representable length."""
        if n < 0:
            raise MatrixError.invalid_shape()
        var order = n - 1 if Self.unit_diagonal and n else n
        var count = _count(order, 8)
        self._n = n
        self._data = List[Float64](length=count, fill=0)

    def order(self) -> Int:
        """Return the number of rows and columns."""
        return self._n

    def stored_count(self) -> Int:
        """Return the packed length, including stored zeros."""
        return len(self._data)

    def _slot(self, i: Int, j: Int) -> Int:
        # Products are bounded by twice the packed length plus 2*n.
        comptime if Self.upper:
            return i * (
                2 * self._n - i + 1 - 2 * Int(Self.unit_diagonal)
            ) // 2 + (j - i - Int(Self.unit_diagonal))
        else:
            return i * (i + 1 - 2 * Int(Self.unit_diagonal)) // 2 + j

    def _position(self, i: Int, j: Int) raises MatrixError -> Int:
        if i < 0 or i >= self._n or j < 0 or j >= self._n:
            raise MatrixError.index_out_of_bounds()
        if (j < i if Self.upper else j > i) or (Self.unit_diagonal and i == j):
            return -1
        return self._slot(i, j)

    def __getitem__(self, i: Int, j: Int) raises MatrixError -> Float64:
        """Read a stored cell, an implicit one or a structural zero."""
        var k = self._position(i, j)
        if k < 0:
            return Float64(Int(i == j))
        return self._data[k]

    def set(mut self, i: Int, j: Int, value: Float64) raises MatrixError:
        """Write a finite stored value. Reject every implicit-cell write."""
        var k = self._position(i, j)
        if k < 0:
            raise MatrixError.storage_bounds()
        if not isfinite(value):
            raise MatrixError.nonfinite_input()
        self._data[k] = value

    def solve(
        self, rhs: ImmSpan[Float64, _]
    ) raises MatrixError -> List[Float64]:
        """Solve one right-hand side, returning an independent vector."""
        return self.solve_many[1](rhs, 1)

    def solve_many[
        width: Int = 1
    ](self, rhs: ImmSpan[Float64, _], columns: Int) raises MatrixError -> List[
        Float64
    ]:
        """Solve row-major right-hand sides with independent SIMD columns.

        Check shape, finite RHS, then signed zero pivots in row order.
        Use widths 1, 2, 4 or 8. Reject nonfinite solutions. Fused updates
        follow substitution order. Zero columns require no pivot. No
        references escape. O(1+n*n*columns) work plus copying the output,
        O(width) scratch. No conditioning estimate.
        """
        _width[width]()
        if columns < 0:
            raise MatrixError.invalid_shape()
        if (self._n and columns > Int.max // self._n) or len(
            rhs
        ) != self._n * columns:
            raise MatrixError.incompatible_shapes()
        if not rhs:
            return List[Float64]()
        for x in rhs:
            if not isfinite(x):
                raise MatrixError.nonfinite_input()
        comptime if not Self.unit_diagonal:
            for i in range(self._n):
                if self._data[self._slot(i, i)] == 0:
                    raise MatrixError.singular_pivot(i)
        var y = List[Float64](capacity=len(rhs))
        y.extend(rhs)
        for t in range(self._n):
            var i = self._n - 1 - t if Self.upper else t
            var start = i * columns
            comptime if width > 1:
                var p = 0
                while columns - p >= width:
                    # SAFETY: the product fits, rows are initialized and
                    # the same full column block fits in every source row.
                    var v = y.unsafe_ptr().unsafe_load[width=width](start + p)
                    for k in range(t):
                        var j = self._n - 1 - k if Self.upper else k
                        var f = SIMD[.float64, width](
                            -self._data[self._slot(i, j)]
                        )
                        var a = y.unsafe_ptr().unsafe_load[width=width](
                            j * columns + p
                        )
                        v = f.fma(a, v)
                    comptime if not Self.unit_diagonal:
                        v /= self._data[self._slot(i, i)]
                    if not isfinite(v).reduce_and():
                        raise MatrixError.arithmetic_failure()
                    y.unsafe_ptr().unsafe_store[width=width](start + p, v)
                    p += width
                # Finish the partial group without crossing row boundaries.
                while p < columns:
                    var v = y[start + p]
                    for k in range(t):
                        var j = self._n - 1 - k if Self.upper else k
                        var f = -self._data[self._slot(i, j)]
                        v = f.fma(y[j * columns + p], v)
                    comptime if not Self.unit_diagonal:
                        v /= self._data[self._slot(i, i)]
                    if not isfinite(v):
                        raise MatrixError.arithmetic_failure()
                    y[start + p] = v
                    p += 1
            else:
                # The scalar traversal can share coefficients across all
                # columns, including a long right-hand-side row.
                for k in range(t):
                    var j = self._n - 1 - k if Self.upper else k
                    var f = -self._data[self._slot(i, j)]
                    for col in range(columns):
                        y[start + col] = f.fma(
                            y[j * columns + col], y[start + col]
                        )
                for col in range(columns):
                    comptime if not Self.unit_diagonal:
                        y[start + col] /= self._data[self._slot(i, i)]
                    if not isfinite(y[start + col]):
                        raise MatrixError.arithmetic_failure()
        return y^
