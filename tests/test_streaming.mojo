"""Independent models and boundary checks for streaming algorithms."""

from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from std.collections import ImmSpan
from datastructures import (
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


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
