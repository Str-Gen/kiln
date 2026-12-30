"""Borrowed triangular solves over canonical compressed sparse rows."""

from std.collections import ImmSpan
from std.math import isfinite
from .dense_matrix import MatrixError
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
        return self._solve[False](rhs)

    def solve_transpose(
        self, rhs: ImmSpan[Float64, _]
    ) raises MatrixError -> List[Float64]:
        """Solve the transposed system in O(1+n+nnz) with constant scratch.

        Apply each solved value to the remaining rows without materializing
        the transpose. Same validation, ownership and errors as solve.
        """
        return self._solve[True](rhs)

    def _solve[
        transpose: Bool
    ](self, rhs: ImmSpan[Float64, _]) raises MatrixError -> List[Float64]:
        if len(rhs) != self.order():
            raise MatrixError.incompatible_shapes()
        for x in rhs:
            if not isfinite(x):
                raise MatrixError.nonfinite_input()
        var y = List[Float64](capacity=len(rhs))
        y.extend(rhs)
        var cols = self._matrix[].column_indices()
        var values = self._matrix[].values()
        var n = self.order()
        for step in range(n):
            var i = n - 1 - step if Self.upper != transpose else step
            var first, stop, pivot = self._row(i)
            var x = y[i]
            comptime if not transpose:
                for u in range(stop - first):
                    var k = stop - 1 - u if Self.upper else first + u
                    x = (-values[k]).fma(y[cols[k]], x)
            comptime if not Self.unit_diagonal:
                x /= pivot
            if not isfinite(x):
                raise MatrixError.arithmetic_failure()
            y[i] = x
            comptime if transpose:
                # A row becomes a column. Every target occurs at most
                # once here and will be solved in a later step.
                for k in range(first, stop):
                    var j = cols[k]
                    y[j] = (-values[k]).fma(x, y[j])
        return y^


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
