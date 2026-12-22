"""Exhaustive sequence witnesses and independent dynamic programs."""

from std.testing import TestSuite, assert_equal, assert_true
from std.collections import ImmSpan
from datastructures import (
    longest_increasing_subsequence,
    increasing_subsequence_length,
)


def _digits(n: Int, var code: Int, base: Int) -> List[Int]:
    var out_data = List[Int]()
    for _ in range(n):
        out_data.append(code % base)
        code //= base
    return out_data^


def _brute(a: ImmSpan[Int, _], allow_ties: Bool) -> Int:
    var best = 0
    for mask in range(1 << len(a)):
        var prev = 0
        var size = 0
        for i in range(len(a)):
            if (mask >> i) & 1:
                if size and (a[i] < prev or (not allow_ties and a[i] == prev)):
                    size = 0
                    break
                prev = a[i]
                size += 1
        best = max(best, size)
    return best


def test_increasing_subsets() raises:
    var count = 1
    for n in range(9):
        for code in range(count):
            var a = _digits(n, code, 3)
            var before = a.copy()
            comptime for ties in [False, True]:
                var expected = _brute(a, ties)
                var indices = longest_increasing_subsequence[ties](a)
                assert_equal(len(indices), expected)
                assert_equal(increasing_subsequence_length[ties](a), expected)
                var selected = List[Int]()
                var previous = -1
                for i in indices:
                    assert_true(previous < i and i < n)
                    if previous >= 0 and not ties:
                        assert_true(a[previous] < a[i])
                    selected.append(a[i])
                    previous = i
                var ordered = selected.copy()
                sort(ordered)
                assert_equal(ordered, selected)
            assert_equal(a, before)
        count *= 3


@fieldwise_init
struct _Entry(Movable):
    var rank: Int
    var description: String


def test_increasing_order_and_complexity() raises:
    var entries = List[_Entry]()
    for key in [3, 3, 1, 2, 2, 0]:
        entries.append(_Entry(key, String("row")))

    def descending(x: _Entry, y: _Entry) -> Bool:
        return x.rank > y.rank

    var strict: List[Int] = [1, 4, 5]
    var weak: List[Int] = [0, 1, 3, 4, 5]
    assert_equal(longest_increasing_subsequence(entries, descending), strict)
    assert_equal(
        longest_increasing_subsequence[True](entries, descending), weak
    )
    assert_equal(
        increasing_subsequence_length[True](entries, descending), len(weak)
    )
    var calls = 0

    def counted(x: Int, y: Int) {mut calls} -> Bool:
        calls += 1
        return x < y

    var data = List[Int]()
    for i in range(4096):
        data.append(i)
    assert_equal(increasing_subsequence_length(data, counted), 4096)
    assert_true(calls <= 12 * 4096)
    var flat = List[Int](length=4096, fill=7)
    assert_equal(longest_increasing_subsequence(flat)[0], 4095)
    assert_equal(increasing_subsequence_length[True](flat), 4096)
    var words: List[String] = ["c", "a", "ant", "b"]
    assert_equal(increasing_subsequence_length(words), 3)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
