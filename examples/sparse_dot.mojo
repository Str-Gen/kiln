from std.sys import simd_width_of
from datastructures import SparseVector, SparseVectorEntry as Entry


def main() raises:
    var left: List[Entry] = [Entry(2, 1e30), Entry(5, 1), Entry(7, -1e30)]
    var right: List[Entry] = [Entry(2, 1), Entry(5, 1), Entry(7, 1)]
    var x = SparseVector(8, left)
    var y = SparseVector(8, right)
    print(x.dot(y))  # Round once, retaining the unit residual.
    print(x.dot[simd_width_of[Float64](), exact=False](y))
