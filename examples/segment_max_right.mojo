"""Find how many contiguous tasks fit into a time budget."""
from datastructures import IntSum, SegmentTree


def main() raises:
    var durations: List[Int] = [2, 5, 0, 1, 7]
    var tree = SegmentTree[IntSum](durations)
    var end = tree.max_right(1, lambda cost: cost <= 5)
    print(end, tree.query(1, end))
    tree.set(3, 0)
    print(tree.max_right(1, lambda cost: cost <= 5))
