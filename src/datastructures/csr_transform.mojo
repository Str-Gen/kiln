"""Diagonals and structure-preserving operations on compressed rows."""

from .dense_matrix import MatrixError
from .sparse_matrix import CSRMatrix
from .sparse_vector import SparseVector


def csr_diagonal(
    a: CSRMatrix, offset: Int = 0
) raises MatrixError -> SparseVector:
    """Own the diagonal whose column minus row is offset.

    Start at the top or left edge. Empty axes and offsets outside
    the rectangle give length zero. Absent entries are implicit zeros.
    Preserve a. For d diagonal positions and r_i stored entries in
    their rows, take O(1+d+sum(log(1+r_i))) time and O(1) scratch
    plus O(1+stored diagonal entries) result space.
    """
    # Test the range before negating. The column count may be Int.max.
    if offset <= -a.rows() or offset >= a.cols():
        return SparseVector(0)
    var row = max(-offset, 0)
    var col = max(offset, 0)
    var length = min(a.rows() - row, a.cols() - col)
    var result = SparseVector(length)
    if a._offsets[row] == a._offsets[row + length]:
        return result^
    for i in range(length):
        var value = a[row + i, col + i]
        if value != 0:
            result._indices.append(i)
            result._values.append(value)
    return result^
