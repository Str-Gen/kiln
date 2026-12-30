"""Reject vector groups that are not powers of two."""
from datastructures import SampleSplitters, bucket_counts_simd


def main() raises:
    var values: List[UInt8] = [1, 2, 3]
    var cuts = SampleSplitters[UInt8](values, 2)
    print(bucket_counts_simd[3](cuts, values))
