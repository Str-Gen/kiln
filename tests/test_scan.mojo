from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal
from datastructures import (
    Monoid,
    IntSum,
    IntMin,
    IntMax,
    inclusive_scan,
    exclusive_scan,
)


def test_all_short_inputs() raises:
    # Recompute each prefix from scratch for every ternary vector up to length 7.
    var cases = 1
    for n in range(8):
        for code in range(cases):
            var digits = code
            var values = List[Int]()
            for _ in range(n):
                values.append(digits % 3 - 1)
                digits //= 3
            var starts = exclusive_scan[IntSum](Span(values), 9)
            var ends = inclusive_scan[IntSum](Span(values), 9)
            comptime for width in [2, 4, simd_width_of[Int]()]:
                assert_equal(
                    exclusive_scan[IntSum, width](Span(values), 9), starts
                )
                assert_equal(
                    inclusive_scan[IntSum, width](Span(values), 9), ends
                )
            assert_equal(len(starts), n)
            assert_equal(len(ends), n)
            for i in range(n):
                var expected = 9
                for j in range(i):
                    expected += values[j]
                assert_equal(starts[i], expected)
                assert_equal(ends[i], expected + values[i])
        cases *= 3


def test_identities_and_subspan() raises:
    var values: List[Int] = [-10, 4, 2, 5, 9]
    var middle = Span(values)[1:4]
    assert_equal(exclusive_scan[IntMin](middle), [Int.max, 4, 2])
    assert_equal(inclusive_scan[IntMax](middle), [4, 4, 5])
    assert_equal(exclusive_scan[IntSum](middle), [0, 4, 6])


def test_extrema_against_stdlib_sort() raises:
    # Mojo 1.3 has no prefix scan. Sort fresh prefixes as an independent
    # oracle for the four extrema operations, including empty prefixes.
    var values: List[Int] = [7, -2, 7, Int.min, 0, Int.max, Int.min]
    var lo_before = exclusive_scan[IntMin](Span(values))
    var hi_before = exclusive_scan[IntMax](Span(values))
    var lo_after = inclusive_scan[IntMin](Span(values))
    var hi_after = inclusive_scan[IntMax](Span(values))
    for i in range(len(values)):
        var prefix = List[Int]()
        for j in range(i):
            prefix.append(values[j])
        sort(prefix)
        assert_equal(lo_before[i], prefix[0] if i else Int.max)
        assert_equal(hi_before[i], prefix[i - 1] if i else Int.min)
        prefix.append(values[i])
        sort(prefix)
        assert_equal(lo_after[i], prefix[0])
        assert_equal(hi_after[i], prefix[i])


struct Join(Monoid):
    comptime Value = String

    @staticmethod
    def identity() -> String:
        return String()

    @staticmethod
    def combine(left: String, right: String) -> String:
        return left + right


def test_order_and_ownership() raises:
    var words: List[String] = ["a", "bc", "d"]
    var seed = String(">")
    var ends = inclusive_scan[Join](Span(words), seed)
    var starts = exclusive_scan[Join](Span(words), seed)
    assert_equal(inclusive_scan[Join, 4](Span(words), seed), ends)
    assert_equal(exclusive_scan[Join, 4](Span(words), seed), starts)
    assert_equal(words[1], "bc")
    words.clear()
    seed += "changed"
    ends[0] += "!"
    assert_equal(ends[1], ">abc")
    assert_equal(ends[2], ">abcd")
    assert_equal(starts[0], ">")
    assert_equal(starts[1], ">a")
    assert_equal(starts[2], ">abc")


def _check_blocks[width: Int]() raises:
    for offset in range(width + 1):
        for n in range(4 * width + 3):
            var data = List[Int](length=n + offset + 1, fill=Int.max)
            for i in range(n):
                data[offset + i] = ((17 * i + n) % 31) - 15
            var values = Span(data)[offset : offset + n]
            for seed in [-17, 0, 9]:
                assert_equal(
                    inclusive_scan[IntSum, width](values, seed),
                    inclusive_scan[IntSum, 1](values, seed),
                )
                assert_equal(
                    exclusive_scan[IntSum, width](values, seed),
                    exclusive_scan[IntSum, 1](values, seed),
                )
            assert_equal(data[len(data) - 1], Int.max)

    # Every seeded prefix fits. Even the first two lanes alone would
    # overflow a signed subrange accumulator in each of these examples.
    for seed in [-1, 1]:
        var data: List[Int] = [42]
        for _ in range(1025):
            if seed == -1:
                data.extend([Int.max, 1, -Int.max, -1])
            else:
                data.extend([Int.min, -1, Int.max, 2])
        var values = Span(data)[1:]
        var ends = inclusive_scan[IntSum, width](values, seed)
        var starts = exclusive_scan[IntSum, width](values, seed)
        assert_equal(ends, inclusive_scan[IntSum, 1](values, seed))
        assert_equal(starts, exclusive_scan[IntSum, 1](values, seed))
        assert_equal(ends[1], Int.max if seed == -1 else Int.min)
        assert_equal(starts[0], seed)
        assert_equal(ends[len(ends) - 1], seed)


def test_blocks_and_signed_boundaries() raises:
    _check_blocks[1]()
    _check_blocks[2]()
    _check_blocks[4]()
    _check_blocks[simd_width_of[Int]()]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
