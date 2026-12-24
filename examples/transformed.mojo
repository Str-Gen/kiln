"""Consume a filtered transform directly in an ordered prefix scan."""
from std.collections import ImmSpan
from datastructures import (
    transformed,
    filtered,
    inclusive_scan,
    IntSum,
    LaneTransform,
    transform_lanes,
)


@fieldwise_init
struct Square(LaneTransform):
    comptime Input = DType.int
    comptime Output = DType.int

    def apply[w: Int](self, x: SIMD[.int, w]) -> SIMD[.int, w]:
        return x * x


def main() raises:
    var items: List[Int] = [-4, 3, 5, -2, 6]
    var nonnegative = filtered(items, lambda x: x >= 0)
    var squares = transformed(nonnegative^, lambda (x: Int) -> Int: x * x)
    print(inclusive_scan[IntSum](squares))
    var all_squares = transform_lanes[4](ImmSpan(items), Square())
    print(all_squares.collect())
