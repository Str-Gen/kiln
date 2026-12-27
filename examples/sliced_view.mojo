from std.collections import ImmSpan
from datastructures import StridedView, sliced_view


def main() raises:
    var x: List[Int] = [1, 2, 3, 4, 5, 6, 7, 8]
    var odd = StridedView(ImmSpan(x), 2).reversed()
    var middle = sliced_view(odd, 1, 3)
    print(middle[0], middle[1])
