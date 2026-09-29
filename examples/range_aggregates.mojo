from datastructures import SegmentTree, IntSum, IntMin, IntMax


def main() raises:
    var values: List[Int] = [5, -2, 7, 3, 1]
    var sums = SegmentTree[IntSum](values)
    var minima = SegmentTree[IntMin](values)
    var maxima = SegmentTree[IntMax](values)
    print("sum [1,4):", sums.query(1, 4))
    print("min / max:", minima.aggregate_all(), maxima.aggregate_all())
    sums.set(2, 10)
    print("updated total:", sums.aggregate_all())
    var snapshot = sums.copy()
    sums.reset()
    print("reset / snapshot:", sums.aggregate_all(), snapshot.aggregate_all())
