from datastructures import LazySegmentTree, IntAffineSum, AffineUpdate


def main() raises:
    var values: List[Int] = [1, 2, 3, 4, 5]
    var totals = LazySegmentTree[IntAffineSum](values)
    totals.update(1, 4, AffineUpdate(1, 10))  # Add ten.
    totals.update(2, 5, AffineUpdate(0, 7))  # Assign seven.
    print("Whole sum:", totals.aggregate_all())  # 34
    print("Range [1,4):", totals.query(1, 4))  # 26
