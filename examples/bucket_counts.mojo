"""Count repeated values on the lower side of each boundary."""
from datastructures import SampleSplitters, bucket_counts_simd


def main() raises:
    var cuts: List[Int32] = [2, 2, 9]
    var durations: List[Int32] = [4, 1, 2, 2, 10, 9, 8, 1, 0]
    var plan = SampleSplitters[Int32](cuts=cuts)
    print(plan.bucket(2))
    print(plan.counts(durations))
    print(bucket_counts_simd(plan, durations))
