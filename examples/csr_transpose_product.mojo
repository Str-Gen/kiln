"""Accumulate observations back to features without materializing Aᵀ."""

from std.collections import ImmSpan
from datastructures import (
    CSRMatrix,
    SparseEntry,
    MatrixView,
    csr_transpose_matvec,
    csr_transpose_dense,
)


def main() raises:
    var entries: List[SparseEntry] = [
        SparseEntry(0, 0, 1),
        SparseEntry(0, 2, 2),
        SparseEntry(1, 2, -1),
    ]
    var a = CSRMatrix(2, 3, entries)
    var x: List[Float64] = [3, 4]
    print(csr_transpose_matvec[4](a, x))
    var signals: List[Float64] = [3, 1, 4, 0]
    var b = MatrixView(ImmSpan(signals), 2, 2)
    print(csr_transpose_dense[4](a, b))
