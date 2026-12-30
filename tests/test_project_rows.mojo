"""Bounded output, callback failures, move-only results and masked tails."""

from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    padded_zip_three,
    project_rows_into,
    project_three_into,
    LaneTripleTransform,
    zip_columns,
    padded_columns,
    ViewError,
    StridedView,
)


@fieldwise_init
struct _Result(Movable):
    var value: Int


def test_invalid_empty_and_fallible() raises:
    var columns: List[List[Int]] = [[1, 2, 3, 4], [10, 20]]
    var rows = padded_columns(ImmSpan(columns), fill=0)
    var output = List[_Result]()
    for _ in range(6):
        output.append(_Result(-1))
    var calls = List[Int]()

    def convert(row: List[Int]) raises {mut calls} -> _Result:
        calls.append(row[0])
        if row[0] == 3:
            raise Error("three")
        return _Result(row[0] + row[1])

    for bad in [Int.min, -1, 5, Int.max]:
        with assert_raises(contains="invalid_start"):
            _ = project_rows_into(rows, MutSpan(output)[:0], convert, start=bad)
    assert_equal(project_rows_into(rows, MutSpan(output)[:0], convert), 0)
    assert_equal(project_rows_into(rows, MutSpan(output), convert, start=4), 0)
    assert_equal(len(calls), 0)
    with assert_raises(contains="three"):
        _ = project_rows_into(rows, MutSpan(output)[1:], convert)
    assert_equal(calls, [1, 2, 3])
    assert_equal(output[0].value, -1)
    assert_equal(output[1].value, 11)
    assert_equal(output[2].value, 22)
    for i in range(3, 6):
        assert_equal(output[i].value, -1)
    assert_equal(
        project_rows_into(rows, MutSpan(output)[3:], convert, start=3), 1
    )
    assert_equal(output[3].value, 4)
    assert_equal(calls, [1, 2, 3, 4])


def test_borrowed_row_paging() raises:
    var columns: List[List[Int]] = [[1, 2, 3, 4], [10, 20, 30, 40]]
    _pages(columns)


def _pages(columns: List[List[Int]]) raises:
    var rows = zip_columns(ImmSpan(columns))

    def convert(row: type_of(rows).Row) raises -> String:
        return String(row[0], "-", row[1])

    var result: List[String] = ["a", "b", "c", "d", "e"]
    var first = project_rows_into(rows, MutSpan(result)[:3], convert)
    assert_equal(first, 3)
    var last = project_rows_into(
        rows, MutSpan(result)[3:], convert, start=first
    )
    assert_equal(last, 1)
    assert_equal(result, ["1-10", "2-20", "3-30", "4-40", "e"])


@fieldwise_init
struct _Mix[d: DType](LaneTripleTransform):
    comptime First = Self.d
    comptime Second = DType.int32
    comptime Third = DType.int16
    comptime Output = DType.int32

    def apply[
        w: Int
    ](self, a: SIMD[Self.d, w], b: SIMD[.int32, w], c: SIMD[.int16, w]) -> SIMD[
        .int32, w
    ]:
        return a.cast[.int32]() * 3 - b + 2 * c.cast[.int32]()


def _check[d: DType, w: Int]() raises:
    var a = List[Scalar[d]]()
    var b = List[Int32]()
    var c = List[Int16]()
    for i in range(2 * w + 8):
        a.append(Scalar[d](i % 97))
        b.append(Int32(5 * i + 2))
        c.append(Int16(7 - i))

    def scalar(row: Tuple[Scalar[d], Int32, Int16]) raises -> Int32:
        return Int32(row[0]) * 3 - row[1] + Int32(row[2]) * 2

    for n in [0, 1, w - 1, w, w + 1, 2 * w + 3]:
        for m in [0, 1, w - 1, w, 2 * w + 1]:
            for stride in [1, 2, Int.max]:
                var x = StridedView(ImmSpan(a)[1 : 1 + n], stride).reversed()
                var y = StridedView(ImmSpan(b)[3 : 3 + m], 1)
                var z = StridedView(ImmSpan(c)[2 : 2 + (n + m) // 2], 1)
                var rows = padded_zip_three(
                    x, y, z, fills=(Scalar[d](3), Int32(-1), Int16(8))
                )
                var count = len(rows)
                var want = List[Int32](length=count, fill=Int32(0))
                assert_equal(
                    project_rows_into(rows, MutSpan(want), scalar), count
                )
                for i in range(count):
                    var p = Int32(x[i]) if i < len(x) else Int32(3)
                    var q = y[i] if i < len(y) else Int32(-1)
                    var r = Int32(z[i]) if i < len(z) else Int32(8)
                    assert_equal(want[i], p * 3 - q + r * 2)
                for cap in [0, 1, w - 1, w, w + 1, 2 * w + 4]:
                    var buf = List[Int32](length=cap + 4, fill=Int32(-9999))
                    var start = min(count, cap % 3)
                    var copied = project_three_into[w](
                        rows, MutSpan(buf)[1 : 1 + cap], _Mix[d](), start=start
                    )
                    assert_equal(copied, min(cap, count - start))
                    for i in range(len(buf)):
                        var expected = (
                            want[start + i - 1] if 1
                            <= i
                            <= copied else Int32(-9999)
                        )
                        assert_equal(buf[i], expected)
                with assert_raises(error=ViewError.invalid_start):
                    _ = project_three_into[w](
                        rows, MutSpan(want), _Mix[d](), start=count + 1
                    )


def test_tails_and_strides() raises:
    comptime for w in [1, 2, 4, 8, 16, 32, 64]:
        _check[DType.uint8, w]()
    _check[DType.float32, 8]()
    _check[DType.int32, 16]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
