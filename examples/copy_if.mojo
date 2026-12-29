"""Resume selected copies after a short output."""

from std.sys import simd_width_of

from datastructures import LanePredicate, copy_if


@fieldwise_init
struct Positive(LanePredicate):
    comptime dtype = DType.int32

    def matches[w: Int](self, x: SIMD[.int32, w]) -> SIMD[.bool, w]:
        return x.gt(0)


def main():
    var data: List[Int32] = [-1, 0, 3, 5, 0, -4, 8, 6]
    var page = List[Int32](length=2, fill=0)
    var first = copy_if(data, page, lambda x: x > 0)
    print(page, first.consumed())
    comptime lanes = simd_width_of[DType.int32]()
    var last = copy_if[lanes](data[first.consumed() :], page, Positive())
    print(page, last.consumed())
