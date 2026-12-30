"""A lane operation must select a supported power-of-two width."""

from std.collections import ImmSpan, MutSpan
from datastructures import (
    padded_zip_three,
    project_three_into,
    LaneTripleTransform,
)


@fieldwise_init
struct _Add(LaneTripleTransform):
    comptime First = DType.int32
    comptime Second = DType.int32
    comptime Third = DType.int32
    comptime Output = DType.int32

    def apply[
        w: Int
    ](self, a: SIMD[.int32, w], b: SIMD[.int32, w], c: SIMD[.int32, w]) -> SIMD[
        .int32, w
    ]:
        return a + b + c


def main() raises:
    var data: List[Int32] = [1, 2, 3]
    var dest: List[Int32] = [0, 0, 0]
    var a = ImmSpan(data)
    var rows = padded_zip_three(a, a, a, fills=(Int32(1), Int32(2), Int32(3)))
    print(project_three_into[3](rows, MutSpan(dest), _Add()))
