"""Split messages into stable priority bands."""
from datastructures import SampleSplitters


def main() raises:
    var cuts = [2, 5]
    var priorities: List[Int] = [4, 8, 2, 1, 7, 3, 5]
    var bands = SampleSplitters[Int](cuts=cuts)
    var offsets = bands.scatter(priorities)
    print(offsets)
    print(priorities)
