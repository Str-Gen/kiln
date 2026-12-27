"""Compare lazy pulls, collected substitution and checked indexed reads."""
from std.benchmark import keep
from std.collections import ImmSpan
from datastructures import (
    generated,
    replaced,
    replaced_if,
    PermutationView,
    transform_lanes,
    LanePredicate,
    ReplaceValue,
    ReplaceIf,
)
from value_timing import header, measure


@fieldwise_init
struct _Negative(LanePredicate, Movable):
    comptime dtype = DType.int32

    def matches[w: Int](self, x: SIMD[Self.dtype, w]) -> SIMD[DType.bool, w]:
        return x.lt(0)


def _lane[w: Int](x: List[Int32], j: Int) raises:
    def run() raises {x} -> UInt64:
        var it = transform_lanes[w](
            ImmSpan(x), ReplaceIf(_Negative(), Int32(17))
        )
        var out_list = it.collect()
        keep(out_list)
        return UInt64(out_list[len(x) // 2] + 32)

    def fixed() raises {x} -> UInt64:
        var it = transform_lanes[w](
            ImmSpan(x), ReplaceValue(Int32(-1), Int32(17))
        )
        var out_list = it.collect()
        keep(out_list)
        return UInt64(out_list[len(x) // 2] + 32)

    measure(1, len(x), w, j, fixed)
    measure(2, len(x), w, j, run)


def _case(n: Int) raises:
    var s = UInt64(20261227)
    var x = List[Int32](capacity=n)
    var order = List[Int](capacity=n)
    for i in range(n):
        s = s * 6364136223846793005 + 1442695040888963407
        x.append(Int32(Int((s >> 32) % 23) - 11))
        order.append((37 * i + 17) % n)
    var view = PermutationView(ImmSpan(x), order^)

    def generate() raises {n} -> UInt64:
        var state = UInt64(20261227)

        def f() {mut state} -> Int32:
            state = state * 6364136223846793005 + 1442695040888963407
            return Int32(Int((state >> 32) % 23) - 11)

        var a = Int(0)
        for value in generated(n, f):
            a += Int(value) + 32
        keep(a)
        return UInt64(a)

    def fixed() raises {x} -> UInt64:
        var a = replaced(x, Int32(-1), Int32(17))
        var out_list = a.collect()
        keep(out_list)
        return UInt64(out_list[len(x) // 2] + 32)

    def test() raises {x} -> UInt64:
        var a = replaced_if(x, lambda v: v < 0, Int32(17))
        var out_list = a.collect()
        keep(out_list)
        return UInt64(out_list[len(x) // 2] + 32)

    def indirect() raises {view} -> UInt64:
        var a = Int(0)
        for value in view:
            a += Int(value) + 32
        keep(a)
        return UInt64(a)

    for j in range(-2, 7):
        measure(0, n, 1, j, generate)
        measure(1, n, 0, j, fixed)
        measure(2, n, 0, j, test)
        comptime for w in [1, 2, 4, 8, 16, 32, 64]:
            _lane[w](x, j)
        measure(3, n, 1, j, indirect)


def main() raises:
    header()
    for n in [1, 17, 257, 4096, 65539]:
        _case(n)
