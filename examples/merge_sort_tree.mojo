"""Count scores between two thresholds within a time window."""
from datastructures import MergeSortTree


def main() raises:
    var values: List[Int] = [5, 8, 2, 5, 5, 11]
    var t = MergeSortTree[Int](values)
    print(t.count(1, 6, 5, 9), t.count_equal(1, 6, 5))
