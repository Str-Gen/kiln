"""Fill a short output page from a larger product."""
from std.collections import ImmSpan, MutSpan
from datastructures import (
    cartesian_pairs,
    project_product_into,
    LanePairTransform,
)


@fieldwise_init
struct Add(LanePairTransform):
    comptime Left = DType.int32
    comptime Right = DType.int32
    comptime Output = DType.int32

    def apply[
        w: Int
    ](self, a: SIMD[.int32, w], b: SIMD[.int32, w]) -> SIMD[.int32, w]:
        return a + b


def main() raises:
    var left: List[Int32] = [10, 20, 30]
    var right: List[Int32] = [1, 2, 3, 4, 5]
    var out = List[Int32](length=6, fill=0)
    var grid = cartesian_pairs(ImmSpan(left), ImmSpan(right))
    var n = project_product_into[4](grid, MutSpan(out), Add(), start=4)
    print(n, out)
