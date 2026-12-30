"""Fill hot product pages with scalar and SIMD numeric transforms."""

from std.benchmark import keep
from std.collections import ImmSpan, MutSpan
from std.testing import assert_equal
from datastructures import (
    cartesian_pairs,
    cartesian_triples,
    project_product_into,
    LanePairTransform,
    LaneTripleTransform,
    StridedView,
)
from value_timing import header, measure


@fieldwise_init
struct _Pair(LanePairTransform):
    comptime Left = DType.uint32
    comptime Right = DType.uint32
    comptime Output = DType.uint32

    def apply[
        w: Int
    ](self, a: SIMD[.uint32, w], b: SIMD[.uint32, w]) -> SIMD[.uint32, w]:
        return 17 * a + b


@fieldwise_init
struct _Triple(LaneTripleTransform):
    comptime First = DType.uint32
    comptime Second = DType.uint32
    comptime Third = DType.uint32
    comptime Output = DType.uint32

    def apply[
        w: Int
    ](
        self, a: SIMD[.uint32, w], b: SIMD[.uint32, w], c: SIMD[.uint32, w]
    ) -> SIMD[.uint32, w]:
        return 17 * a + 5 * b + c


def _case[w: Int](n: Int, mode: Int) raises:
    var left: List[UInt32] = [2, 3, 7, 9, 13, 16, 21]
    var middle: List[UInt32] = [1, 8, 19]
    var right = List[UInt32]()
    for i in range(2 * n + 1):
        right.append(UInt32(i * 3 + 1))
    var a = StridedView(ImmSpan(left), 1)
    var b = StridedView(ImmSpan(middle), 1)
    var c = StridedView(ImmSpan(right)[1 : n + 1], 1)
    if mode == 1 or mode == 4:
        c = StridedView(ImmSpan(right)[1:], 2).reversed()
    var pairs = cartesian_pairs(a, c)
    var triples = cartesian_triples(a, b, c)
    var count = n + 5 if mode == 2 else (
        len(pairs) if mode < 3 else len(triples)
    )
    var start = n - 3 if mode == 2 else 0
    var buffer = List[UInt32](length=count + 2, fill=0)
    var dest = MutSpan(buffer)[1 : count + 1]

    def run() raises {pairs, triples, mode, start, mut dest} -> UInt64:
        var k: Int
        if mode < 3:
            k = project_product_into[w](pairs, dest, _Pair(), start=start)
        else:
            k = project_product_into[w](triples, dest, _Triple(), start=start)
        keep(dest)
        var h = UInt64(k)
        h = h * 257 + UInt64(dest[0])
        h = h * 257 + UInt64(dest[k // 2])
        return h * 257 + UInt64(dest[k - 1])

    _ = run()
    for i in range(count):
        var index = start + i
        var row = index // n
        var factor = row // 3 if mode >= 3 else row
        var value = 17 * a[factor] + c[index % n]
        if mode >= 3:
            value += 5 * b[row % 3]
        assert_equal(dest[i], value)
    var reps = max(2, 32768 // count)
    for sample in range(-2, 7):
        measure(mode, n, w, sample, run, repetitions=reps)


def main() raises:
    header()
    for n in [7, 65, 257, 4099]:
        for mode in range(5):
            comptime for w in [1, 4, 8, 16, 32, 64]:
                _case[w](n, mode)
