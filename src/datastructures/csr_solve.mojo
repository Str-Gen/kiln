"""Borrowed triangular solves over canonical compressed sparse rows."""

from std.collections import ImmSpan
from std.math import isfinite
from .dense_matrix import MatrixError
from .packed_matrix import _width
from .sparse_matrix import CSRMatrix


struct CSRTriangular[unit_diagonal: Bool, o: ImmOrigin, upper: Bool = False](
    Copyable, Movable
):
    """Borrow a checked square triangular matrix for repeated substitution.

    O(1) storage and copies. Finish using the view before moving or
    destroying the immutable matrix. Each solve owns its output.
    """

    var _matrix: Pointer[CSRMatrix, Self.o]

    def __init__(
        out self, matrix: Pointer[CSRMatrix, Self.o]
    ) raises MatrixError:
        """Check shape and increasing row endpoints in O(1+n) time.

        Require a stored nonzero diagonal unless unit_diagonal is true.
        A unit diagonal may be omitted or stored as one. Report the first
        bad row, including a singular_pivot index for missing pivots.
        """
        if matrix[].rows() != matrix[].cols():
            raise MatrixError.invalid_shape()
        var offsets = matrix[].row_offsets()
        var cols = matrix[].column_indices()
        var values = matrix[].values()
        for i in range(matrix[].rows()):
            var start = offsets[i]
            var stop = offsets[i + 1]
            var pos = start if Self.upper else stop - 1
            var present = start < stop
            if present and (cols[pos] < i if Self.upper else cols[pos] > i):
                raise MatrixError.invalid_shape()
            var diagonal = present and cols[pos] == i
            comptime if Self.unit_diagonal:
                if diagonal and values[pos] != 1:
                    raise MatrixError.invalid_shape()
            else:
                if not diagonal:
                    raise MatrixError.singular_pivot(i)
        self._matrix = matrix

    def order(self) -> Int:
        """Return the number of rows in O(1) time without mutation."""
        return self._matrix[].rows()

    @inline(.always)
    def _row(self, i: Int) -> Tuple[Int, Int, Float64]:
        var offsets = self._matrix[].row_offsets()
        var start = offsets[i]
        var stop = offsets[i + 1]
        var pos = start if Self.upper else stop - 1
        var pivot = Float64(1)
        comptime if Self.unit_diagonal:
            if start == stop or self._matrix[].column_indices()[pos] != i:
                return start, stop, pivot
        else:
            pivot = self._matrix[].values()[pos]
        comptime if Self.upper:
            return start + 1, stop, pivot
        else:
            return start, stop - 1, pivot

    def solve(
        self, rhs: ImmSpan[Float64, _]
    ) raises MatrixError -> List[Float64]:
        """Solve one system in O(1+n+nnz) time with constant scratch.

        Require n finite inputs. Return a fresh list, empty at order zero.
        Apply fused updates in substitution order. Reject a nonfinite result.
        Neither input is modified. No RHS reference escapes.
        """
        return self.solve_many[1](rhs, 1)

    def solve_transpose(
        self, rhs: ImmSpan[Float64, _]
    ) raises MatrixError -> List[Float64]:
        """Solve the transposed system in O(1+n+nnz) with constant scratch.

        Apply each solved value to the remaining rows without materializing
        the transpose. Same validation, ownership and errors as solve.
        """
        return self.solve_many[1, True](rhs, 1)

    def solve_many[
        width: Int = 1, transpose: Bool = False
    ](self, rhs: ImmSpan[Float64, _], columns: Int) raises MatrixError -> List[
        Float64
    ]:
        """Solve n by columns row-major data with optional transposition.

        Require nonnegative columns and exactly n*columns finite entries.
        Width 1, 2, 4 or 8 operates across independent right-hand sides.
        Return an owned row-major result, empty if either extent is zero.
        No mutation or retained RHS. Same arithmetic errors as solve.
        O(1+(n+nnz)*columns) time, O(width) scratch besides output.
        """
        _width[width]()
        var n = self.order()
        if columns < 0:
            raise MatrixError.invalid_shape()
        if (n and columns > Int.max // n) or len(rhs) != n * columns:
            raise MatrixError.incompatible_shapes()
        if not len(rhs):
            return List[Float64]()
        if len(rhs) > Int.max // 8:
            raise MatrixError.storage_bounds()
        var pos = 0
        while len(rhs) - pos >= width:
            # SAFETY: this complete group lies inside the borrowed span.
            var group = rhs.unsafe_ptr().unsafe_load[width=width](pos)
            if not isfinite(group).reduce_and():
                raise MatrixError.nonfinite_input()
            pos += width
        comptime if width > 1:
            while pos < len(rhs):
                if not isfinite(rhs[pos]):
                    raise MatrixError.nonfinite_input()
                pos += 1
        var y = List[Float64](capacity=len(rhs))
        y.extend(rhs)
        for step in range(n):
            var i = n - 1 - step if Self.upper != transpose else step
            var first, stop, pivot = self._row(i)
            var col = 0
            while columns - col >= width:
                self._block[width, transpose](
                    y, columns, i, first, stop, pivot, col
                )
                col += width
            # Decompose the suffix into descending powers of two.
            comptime for tail in [4, 2, 1]:
                comptime if tail < width:
                    if columns - col >= tail:
                        self._block[tail, transpose](
                            y, columns, i, first, stop, pivot, col
                        )
                        col += tail
        return y^

    @inline(.always)
    def _block[
        w: Int, transpose: Bool
    ](
        self,
        mut y: List[Float64],
        m: Int,
        i: Int,
        first: Int,
        stop: Int,
        pivot: Float64,
        col: Int,
    ) raises MatrixError:
        # SAFETY: n*m fits and y owns that many initialized elements.
        # All CSR columns are in [0,n) and col+w<=m in every visited row.
        var cols = self._matrix[].column_indices()
        var values = self._matrix[].values()
        var ptr = y.unsafe_ptr()
        var x = ptr.unsafe_load[width=w](i * m + col)
        comptime if not transpose:
            for u in range(stop - first):
                var k = stop - 1 - u if Self.upper else first + u
                var v = ptr.unsafe_load[width=w](cols[k] * m + col)
                x = SIMD[.float64, w](-values[k]).fma(v, x)
        comptime if not Self.unit_diagonal:
            x /= pivot
        if not isfinite(x).reduce_and():
            raise MatrixError.arithmetic_failure()
        ptr.unsafe_store[width=w](i * m + col, x)
        comptime if transpose:
            # Each remaining row is updated at most once in this step.
            for k in range(first, stop):
                var pos = cols[k] * m + col
                var v = ptr.unsafe_load[width=w](pos)
                v = SIMD[.float64, w](-values[k]).fma(x, v)
                ptr.unsafe_store[width=w](pos, v)


def csr_lower[
    unit_diagonal: Bool = False
](a: CSRMatrix) raises MatrixError -> CSRTriangular[
    unit_diagonal, origin_of(a)
]:
    """Borrow and validate a lower triangle, including order zero.

    Check shape, the last column of each row and diagonal policy in
    O(1+n) time and constant space. See CSRTriangular for errors.
    """
    return CSRTriangular[unit_diagonal, origin_of(a)](Pointer(to=a))


def csr_upper[
    unit_diagonal: Bool = False
](a: CSRMatrix) raises MatrixError -> CSRTriangular[
    unit_diagonal, origin_of(a), True
]:
    """Borrow and validate a square upper triangle, including order zero.

    Check row starts and pivots in O(1+n) time and constant space.
    Same errors and borrowing as csr_lower. Solve in reverse order.
    """
    return CSRTriangular[unit_diagonal, origin_of(a), True](Pointer(to=a))
