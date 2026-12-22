"""Independent models and boundary checks for streaming algorithms."""

from std.memory import ArcPointer, bitcast
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from std.collections import ImmSpan
from datastructures import (
    transform_reduce,
    dot_product,
    Monoid,
    IntSum,
    IntMax,
    inclusive_scan,
    StreamError,
    segmented_inclusive_scan,
)


def _model(
    values: ImmSpan[Int, _], flags: ImmSpan[UInt8, _], seed: Int
) -> List[Int]:
    var result = List[Int]()
    for i in range(len(values)):
        var start = i
        while start and flags[start] == 0:
            start -= 1
        var total = seed
        for j in range(start, i + 1):
            total += values[j]
        result.append(total)
    return result^


def test_segment_masks() raises:
    for n in range(13):
        var values = List[Int]()
        for j in range(n):
            values.append((7 * j + 5) % 13 - 6)
        for mask in range(1 << n):
            var flags = List[UInt8]()
            for i in range(n):
                flags.append(UInt8(255 if (mask >> i) & 1 else 0))
            var expected = _model(values, flags, -7)
            var result = segmented_inclusive_scan[IntSum](values, flags, -7)
            assert_equal(result, expected)
            comptime for w in [2, 4, 8, 16]:
                assert_equal(
                    segmented_inclusive_scan[IntSum, w](values, flags, -7),
                    expected,
                )
            if not mask:
                assert_equal(result, inclusive_scan[IntSum](values, -7))


struct _Join(Monoid):
    comptime Value = String

    @staticmethod
    def identity() -> String:
        return String()

    @staticmethod
    def combine(a: String, b: String) -> String:
        return a + b


def test_segment_ownership_and_order() raises:
    var input: List[String] = ["a", "b", "bc", "c", "d", "e"]
    var reset: List[UInt8] = [0, 0, 1, 128, 0, 0]
    var seed = String(">")
    var expected: List[String] = [">a", ">ab", ">bc", ">c", ">cd", ">cde"]
    var out_data = segmented_inclusive_scan[_Join, 4](input, reset, seed)
    input[0] = "changed"
    assert_equal(out_data, expected)
    out_data[3] = "discarded"
    assert_equal(input[3], String("c"))
    assert_equal(seed, String(">"))
    assert_equal(out_data[5], String(">cde"))
    var nums: List[Int] = [4, 3, -2, 7, 2, 9]
    var peaks = segmented_inclusive_scan[IntMax](nums, reset)
    for i in range(len(nums)):
        var j = i
        while j and reset[j] == 0:
            j -= 1
        var copy = List[Int]()
        for v in nums[j : i + 1]:
            copy.append(v)
        sort(copy)
        assert_equal(peaks[i], copy[len(copy) - 1])


def test_segment_lengths() raises:
    var x: List[Int] = [1, 2]
    var flags: List[UInt8] = [0, 1]
    with assert_raises(error=StreamError.length_mismatch()):
        _ = segmented_inclusive_scan[IntSum](x, flags[:1])
    with assert_raises(error=StreamError.length_mismatch()):
        _ = segmented_inclusive_scan[IntSum](x[:1], flags)


def test_segment_blocks_and_tails() raises:
    var values = List[Int]()
    var flags = List[UInt8]()
    var state = UInt64(20261222)
    for i in range(144):
        state = state * 6364136223846793005 + 1442695040888963407
        values.append(Int(state >> 58) - 32)
        flags.append(
            UInt8(state >> 56) if i // 32 == 1
            or (i >= 64 and state >> 61 == 0) else 0
        )
    for n in range(128):
        var start = n % 16
        var a = values[start : start + n]
        var b = flags[15 - start : 15 - start + n]
        var expected = _model(a, b, 13)
        comptime for w in [1, 2, 4, 8, 16]:
            assert_equal(
                segmented_inclusive_scan[IntSum, w](a, b, 13), expected
            )
    var extremes: List[Int] = [Int.max, 1, -1, 1, 1, Int.max, 1, -1]
    var reset: List[UInt8] = [0, 0, 0, 0, 25, 0, 0, 0]
    var expected = _model(extremes, reset, -2)
    comptime for w in [1, 2, 4, 8, 16]:
        assert_equal(
            segmented_inclusive_scan[IntSum, w](extremes, reset, -2), expected
        )
    assert_true(expected[6] == Int.max)


def test_paired_order() raises:
    var indices: List[Int] = [2, 0, 1, 3]
    var names: List[String] = ["r", "a", "b", "t"]
    var calls = ArcPointer[String](String())

    def pair(x: Int, s: String) {calls} -> String:
        calls[].write(x)
        return s + String(x)

    def join(acc: String, s: String) {calls} -> String:
        calls[].write(".")
        return acc + s

    var result = transform_reduce(indices, names, String("#"), pair, join)
    assert_equal(result, String("#r2a0b1t3"))
    assert_equal(calls[], String("2.0.1.3."))
    names[0] = "changed"
    assert_equal(result, String("#r2a0b1t3"))
    assert_equal(
        transform_reduce(indices[:0], names[:0], String("old"), pair, join),
        String("old"),
    )
    with assert_raises(error=StreamError.length_mismatch()):
        _ = transform_reduce(indices[:3], names, String("#"), pair, join)
    assert_equal(calls[], String("2.0.1.3."))


def test_paired_materialization() raises:
    var a = List[Int]()
    var b = List[UInt8]()
    var state = UInt64(20261222)
    for _ in range(258):
        var terms = List[Int]()
        for x, y in zip(a, b):
            terms.append(x - Int(y))
        var acc = String("P")
        for t in terms:
            acc.write("|", t)

        def pair(x: Int, y: UInt8) -> Int:
            return x - Int(y)

        def join(acc: String, t: Int) -> String:
            return acc + "|" + String(t)

        assert_equal(transform_reduce(a, b, String("P"), pair, join), acc)
        state = state * 6364136223846793005 + 1442695040888963407
        a.append(Int(state >> 55))
        b.append(UInt8(state >> 16))


def test_dot_order() raises:
    var a: List[Float64] = [1e16, 1, -1e16, 1]
    var b: List[Float64] = [1, 1, 1, 1]
    assert_equal(dot_product(a, b), Float64(1))
    assert_equal(dot_product(b, b, -4), Float64(0))
    assert_equal(dot_product(a[:0], b[:0], -7), Float64(-7))
    with assert_raises(error=StreamError.length_mismatch()):
        _ = dot_product(a, b[:3])
    # The two rounded products are both units with opposite signs.
    var p = Float64(1) + Float64(1) / 134217728
    var q = Float64(1) - Float64(1) / 134217728
    var c: List[Float64] = [-1, p]
    var d: List[Float64] = [1, q]
    assert_equal(dot_product(c, d), Float64(0))


def _lane_model(
    a: ImmSpan[Float64, _], b: ImmSpan[Float64, _], seed: Float64, width: Int
) -> Float64:
    var products = List[Float64]()
    for x, y in zip(a, b):
        products.append(x * y)
    var total = seed
    var blocks = len(a) // width if width > 1 else 0
    if blocks:
        for i in range(width):
            var acc = Float64(0)
            for k in range(blocks):
                acc += products[k * width + i]
            total += acc
    for j in range(blocks * width, len(a)):
        total += products[j]
    return total


def test_reordered_dot() raises:
    var a: List[Float64] = [1e16, 1, -1e16, 1]
    var b: List[Float64] = [1, 1, 1, 1]
    assert_equal(dot_product[2](a, b), Float64(2))
    assert_equal(dot_product[4](a, b), Float64(1))
    with assert_raises(error=StreamError.length_mismatch()):
        _ = dot_product[4](a[:3], b)
    var state = UInt64(20261222)
    for _ in range(271):
        state = state * 6364136223846793005 + 1442695040888963407
        a.append(Float64(Int(state >> 39) - 16777216) / 113)
        b.append(Float64(Int((state >> 8) & 65535) - 32768) / 17)
    for n in range(259):
        var x = a[1 : 1 + n]
        var start = n % 16
        var y = b[start : start + n]
        var seed = Float64(-0.0) if n == 0 else Float64(0.125)
        comptime for w in [1, 2, 4, 8, 16]:
            var actual = dot_product[w](x, y, seed)
            assert_equal(
                bitcast[.uint64](actual),
                bitcast[.uint64](_lane_model(x, y, seed, w)),
            )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
