"""Pair a common prefix or require equal lengths before writing."""
from std.collections import ImmSpan, MutSpan
from datastructures import zip_view, ZipPolicy, zip_lanes, LanePairTransform


@fieldwise_init
struct Difference(LanePairTransform):
    comptime Left = DType.int
    comptime Right = DType.int
    comptime Output = DType.int

    def apply[
        w: Int
    ](self, a: SIMD[.int, w], b: SIMD[.int, w]) -> SIMD[.int, w]:
        return a - b


def main() raises:
    var current: List[Int] = [9, 3, 5, 6, 2, 7]
    var prior: List[Int] = [1, 4, 2, 7, 0]
    var pairs = zip_view(ImmSpan(current), ImmSpan(prior))
    var changes = zip_lanes[4](pairs, Difference())
    print(changes.collect())
    var same = zip_view(
        MutSpan(current)[:5], ImmSpan(prior), policy=ZipPolicy.equal
    )
    for i in range(len(same)):
        same.left(i) += same.right(i)
    print(current)
