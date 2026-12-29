"""Bounded selection, resumable calls and width-independent order."""

from std.collections import ImmSpan
from std.iter import filter
from std.math import inf, nan
from std.memory import bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal

from datastructures import LanePredicate, copy_if


def test_masks_trace_and_resume() raises:
    for n in range(11):
        for mask in range(1 << n):
            var data = List[Int]()
            for i in range(n):
                data.append(2 * i + ((mask >> i) & 1))
            var expected = List[Int]()
            for item in filter(data, lambda x: x % 2 == 1):
                expected.append(item)
            for capacity in range(n + 2):
                var seen = List[Int]()

                def odd(x: Int) {mut seen} -> Bool:
                    seen.append(x)
                    return x % 2 == 1

                var out_data = List[Int](length=capacity + 2, fill=-1)
                var c = copy_if(data, out_data[1 : capacity + 1], odd)
                var used = min(capacity, len(expected))
                var end = n if used == len(expected) else expected[used] // 2
                assert_equal(c.consumed(), end)
                assert_equal(c.matched, used)
                assert_equal(c.rejected, end - used)
                assert_equal(len(seen), min(n, end + 1))
                for i in range(len(seen)):
                    assert_equal(seen[i], data[i])
                assert_equal(out_data[0], -1)
                for i in range(capacity + 1):
                    assert_equal(
                        out_data[1 + i], expected[i] if i < used else -1
                    )
                var rest = List[Int](length=len(expected) - used, fill=-1)
                var tail = copy_if(data[end:], rest, lambda x: x % 2 == 1)
                assert_equal(tail.consumed(), n - end)
                assert_equal(tail.matched, len(expected) - used)
                for i in range(len(rest)):
                    assert_equal(rest[i], expected[i + used])


@fieldwise_init
struct _AtLeast[d: DType](LanePredicate):
    comptime dtype = Self.d
    var limit: Scalar[Self.d]

    def matches[w: Int](self, x: SIMD[Self.d, w]) -> SIMD[.bool, w]:
        return x.ge(self.limit)


def _lanes[d: DType, w: Int]() raises:
    var values = List[Scalar[d]](length=2 * w + 5, fill=0)
    for i in range(len(values)):
        values[i] = Scalar[d]((37 * i + 13) % 31)
    var input = ImmSpan(values)[1:]
    for n in [0, 1, w - 1, w, w + 1, 2 * w - 1, 2 * w, 2 * w + 1, 2 * w + 3]:
        for bound in [0, 1, 13, 30, 31]:
            var low = Scalar[d](bound)
            var selected = List[Int]()
            for i in range(n):
                if input[i] >= low:
                    selected.append(i)
            for cap in range(len(selected) + 2):
                var dest = List[Scalar[d]](length=cap + 2, fill=99)
                var result = copy_if[w](
                    input[:n], dest[1 : cap + 1], _AtLeast[d](low)
                )
                var end = n if cap >= len(selected) else selected[cap]
                assert_equal(result.consumed(), end)
                assert_equal(result.matched, min(cap, len(selected)))
                assert_equal(dest[0], 99)
                for i in range(cap + 1):
                    var value = input[
                        selected[i]
                    ] if i < result.matched else Scalar[d](99)
                    assert_equal(dest[i + 1], value)


def test_dtype_width_tail_and_sentinel_matrix() raises:
    comptime for d in [
        DType.uint8,
        DType.int16,
        DType.int32,
        DType.int64,
        DType.float32,
        DType.float64,
    ]:
        _lanes[d, 1]()
        _lanes[d, simd_width_of[d]()]()
    comptime for w in [2, 4, 8, 16, 32, 64]:
        _lanes[DType.uint8, w]()


def test_preserve_float_bits_and_default_width() raises:
    var input: List[Float64] = [
        -0.0,
        nan[.float64](),
        0.0,
        inf[.float64](),
        -1.0,
    ]
    var output: List[Float64] = [-2.0, -2.0, -2.0]
    var p = _AtLeast[DType.float64](0)
    var a = copy_if(input, output, p)
    assert_equal(a.consumed(), 5)
    assert_equal(a.matched, 3)
    var other = List[Float64](length=3, fill=0)
    var b = copy_if[4](input, other, p)
    assert_equal(a, b)
    for i in range(3):
        var index = 0 if i == 0 else i + 1
        assert_equal(
            bitcast[.uint64](output[i]), bitcast[.uint64](input[index])
        )
        assert_equal(bitcast[.uint64](other[i]), bitcast[.uint64](input[index]))


def test_owned_strings_and_duplicate_values() raises:
    var words: List[String] = ["zero", "a", "a", "three", "z"]
    var keep: List[String] = ["old", "old"]
    var c = copy_if(words, keep, lambda s: s.byte_length() == 1)
    assert_equal(keep, ["a", "a"])
    assert_equal(c.consumed(), 4)
    keep[0] += "b"
    assert_equal(words[1], "a")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
