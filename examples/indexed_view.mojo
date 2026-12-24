"""Number alternating entries from the end without copying the cells."""

from std.collections import MutSpan
from datastructures import StridedView, indexed_view


def main() raises:
    var prices: List[Int] = [4, 8, 7, 9, 3]
    var backwards = StridedView[Int, _](MutSpan(prices), 1).reversed()
    for cell in indexed_view(backwards.every(2), start=1):
        cell.value() += cell.index
    print(prices)
