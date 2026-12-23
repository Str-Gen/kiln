from datastructures import OrderedMultiSet


def main() raises:
    comptime Bag = OrderedMultiSet[Int]
    var batch = Bag.from_sorted_runs([(1, 2), (3, 1), (3, 2)])
    print(batch.values())
    var merged = Bag.from_sorted([1, 4], [2, 4, 5])
    print(merged.count(4))
