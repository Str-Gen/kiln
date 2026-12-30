"""Borrowed triangular solves over canonical compressed sparse rows."""

from std.collections import ImmSpan
from std.math import isfinite
from .dense_matrix import MatrixError
from .sparse_matrix import CSRMatrix


struct CSRTriangular[unit_diagonal: Bool, o: ImmOrigin](Copyable, Movable):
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
            var last = offsets[i + 1] - 1
            var present = last >= offsets[i]
            if present and cols[last] > i:
                raise MatrixError.invalid_shape()
            var diagonal = present and cols[last] == i
            comptime if Self.unit_diagonal:
                if diagonal and values[last] != 1:
                    raise MatrixError.invalid_shape()
            else:
                if not diagonal:
                    raise MatrixError.singular_pivot(i)
        self._matrix = matrix

    def order(self) -> Int:
        """Return the number of rows in O(1) time without mutation."""
        return self._matrix[].rows()

    def solve(
        self, rhs: ImmSpan[Float64, _]
    ) raises MatrixError -> List[Float64]:
        """Solve one system in O(1+n+nnz) time with constant scratch.

        Require n finite inputs. Return a fresh list, empty at order zero.
        Apply fused updates in column order. Reject a nonfinite solution.
        Neither input is modified. No RHS reference escapes.
        """
        if len(rhs) != self.order():
            raise MatrixError.incompatible_shapes()
        for x in rhs:
            if not isfinite(x):
                raise MatrixError.nonfinite_input()
        var y = List[Float64](capacity=len(rhs))
        var offsets = self._matrix[].row_offsets()
        var cols = self._matrix[].column_indices()
        var values = self._matrix[].values()
        for i in range(self.order()):
            var first = offsets[i]
            var stop = offsets[i + 1]
            comptime if Self.unit_diagonal:
                if stop > first and cols[stop - 1] == i:
                    stop -= 1
            else:
                stop -= 1
            var x = rhs[i]
            for k in range(first, stop):
                x = (-values[k]).fma(y[cols[k]], x)
            comptime if not Self.unit_diagonal:
                x /= values[stop]
            if not isfinite(x):
                raise MatrixError.arithmetic_failure()
            y.append(x)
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
