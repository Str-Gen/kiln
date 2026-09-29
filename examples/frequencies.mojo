from datastructures import FenwickTree


def main() raises:
    var counts = FenwickTree(10)
    for bucket in [2, 5, 2, 0, 9, 5, 2]:
        counts.add(bucket, 1)
    print("Observations below bucket 5:", counts.prefix_sum(5))
    print("Observations in buckets [2,6):", counts.range_sum(2, 6))
    counts.add(2, -1)
    counts.set(9, 0)
    print("Bucket 2 after removal:", counts.get(2))
    var snapshot = counts.copy()
    counts.reset()
    print("Snapshot total:", snapshot.prefix_sum(len(snapshot)))
    print("Reset total:", counts.prefix_sum(len(counts)))
