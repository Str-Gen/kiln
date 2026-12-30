"""Product pages stop at row boundaries, unaligned tails and callback errors."""
from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    cartesian_pairs,
    cartesian_triples,
    project_product_into,
    project_rows_into,
    LanePairTransform,
    LaneTripleTransform,
    StridedView,
    ViewError,
)


@fieldwise_init
struct _Pair[d: DType](LanePairTransform):
    comptime Left = Self.d
    comptime Right = DType.int16
    comptime Output = DType.int32

    def apply[
        w: Int
    ](self, a: SIMD[Self.d, w], b: SIMD[.int16, w]) -> SIMD[.int32, w]:
        return a.cast[.int32]() * 3 + b.cast[.int32]()


@fieldwise_init
struct _Triple[d: DType](LaneTripleTransform):
    comptime First = Self.d
    comptime Second = DType.int32
    comptime Third = DType.int16
    comptime Output = DType.int32

    def apply[
        w: Int
    ](self, a: SIMD[Self.d, w], b: SIMD[.int32, w], c: SIMD[.int16, w]) -> SIMD[
        .int32, w
    ]:
        return a.cast[.int32]() * 3 - 2 * b + c.cast[.int32]()


def _exercise[d: DType, w: Int]() raises:
    var left = List[Scalar[d]]()
    for i in range(7):
        left.append(Scalar[d](i + 2))
    var mid: List[Int32] = [-2, 5, 11]
    var right = List[Int16]()
    for i in range(6 * w + 19):
        right.append(Int16(i - 19))
    var a = StridedView(ImmSpan(left)[1:], 2).reversed()
    var b = StridedView(ImmSpan(mid), 1)
    for n in [0, 1, w - 1, w, w + 1, 2 * w + 3]:
        for stride in [1, 2, 3]:
            var y = StridedView(ImmSpan(right)[1 : 1 + n * stride], stride)
            for rev in range(2):
                var c = y.reversed() if rev else y.copy()
                var pairs = cartesian_pairs(a, c)
                var triples = cartesian_triples(a, b, c)
                for start in [0, max(0, n - 1), n, min(3 * n, n + 1), 3 * n]:
                    for cap in [0, 1, w - 1, w, w + 1, 3 * w + 7]:
                        var out = List[Int32](length=cap + 4, fill=-9000)
                        var dest = MutSpan(out)[1 : 1 + cap]
                        var count = project_product_into[w](
                            pairs, dest, _Pair[d](), start=start
                        )
                        assert_equal(count, min(cap, len(pairs) - start))
                        for j in range(len(out)):
                            var value = Int32(-9000)
                            if 1 <= j <= count:
                                var k = start + j - 1
                                value = 3 * Int32(a[k // n]) + Int32(c[k % n])
                            assert_equal(out[j], value)
                            out[j] = -9000
                        count = project_product_into[w](
                            triples,
                            MutSpan(out)[1 : 1 + cap],
                            _Triple[d](),
                            start=start,
                        )
                        assert_equal(count, min(cap, len(triples) - start))
                        for j in range(len(out)):
                            var value = Int32(-9000)
                            if 1 <= j <= count:
                                var k = start + j - 1
                                value = (
                                    3 * Int32(a[k // n // 3])
                                    - 2 * b[(k // n) % 3]
                                    + Int32(c[k % n])
                                )
                            assert_equal(out[j], value)
                var buffer = List[Int32]()
                with assert_raises(error=ViewError.invalid_start):
                    _ = project_product_into[w](
                        pairs, MutSpan(buffer), _Pair[d](), start=-1
                    )
                with assert_raises(error=ViewError.invalid_start):
                    _ = project_product_into[w](
                        triples,
                        MutSpan(buffer),
                        _Triple[d](),
                        start=len(triples) + 1,
                    )


def test_all_widths() raises:
    comptime for w in [1, 2, 4, 8, 16, 32, 64]:
        _exercise[DType.uint8, w]()
    _exercise[DType.float32, 8]()


def _ordered(a: List[Int], b: List[Int]) raises:
    var pairs = cartesian_pairs(ImmSpan(a), ImmSpan(b))
    var calls = List[Int]()

    def convert(row: type_of(pairs).Row) raises {mut calls} -> Int:
        var value = row.first() * 10 + row.second()
        calls.append(value)
        if value == 24:
            raise Error("stop")
        return value

    var dest: List[Int] = [-1, -1, -1, -1, -1]
    with assert_raises(contains="stop"):
        _ = project_rows_into(pairs, MutSpan(dest), convert, start=1)
    assert_equal(calls, [14, 15, 23, 24])
    assert_equal(dest, [14, 15, 23, -1, -1])


def test_scalar_callback_order() raises:
    _ordered([1, 2, 3], [3, 4, 5])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
