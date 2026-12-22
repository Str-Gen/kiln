"""Exhaustive sequence witnesses and independent dynamic programs."""

from std.testing import TestSuite, assert_equal, assert_true
from std.collections import ImmSpan
from datastructures import (
    longest_common_subsequence,
    common_subsequence_length,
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


def _table_length(a: ImmSpan[Int, _], b: ImmSpan[Int, _]) -> Int:
    var stride = len(b) + 1
    var cells = List[Int](length=(len(a) + 1) * stride, fill=0)
    for i in range(len(a)):
        for j in range(len(b)):
            var at = (i + 1) * stride + j + 1
            var best = max(cells[at - 1], cells[at - stride])
            if a[i] == b[j]:
                best = max(best, 1 + cells[at - stride - 1])
            cells[at] = best
    return cells[len(cells) - 1]


def _verify_common(
    a: ImmSpan[Int, _], b: ImmSpan[Int, _], expected: Int
) raises:
    var pairs = longest_common_subsequence(a, b)
    assert_equal(len(pairs), expected)
    assert_equal(common_subsequence_length(a, b), expected)
    var left = -1
    var right = -1
    for i in range(len(pairs)):
        var u = pairs[i][0]
        var v = pairs[i][1]
        assert_true(left < u and u < len(a))
        assert_true(right < v and v < len(b))
        assert_equal(a[u], b[v])
        left = u
        right = v


def test_common_exhaustive() raises:
    for m in range(7):
        for x in range(1 << m):
            var a = _digits(m, x, 2)
            for n in range(7):
                for y in range(1 << n):
                    var b = _digits(n, y, 2)
                    _verify_common(a, b, _table_length(a, b))


def test_common_skew_and_ties() raises:
    var a = List[Int](length=65539, fill=9)
    var b: List[Int] = [2, 3]
    _verify_common(a, b, 0)
    a[0] = 2
    a[len(a) - 1] = 3
    _verify_common(a, b, 2)
    _verify_common(b, a, 2)
    _verify_common(a, a[:3], 3)
    var left: List[String] = ["a", "b"]
    var right: List[String] = ["b", "a"]
    var pairs = longest_common_subsequence(left, right)
    assert_equal(len(pairs), 1)
    assert_equal(pairs[0][0], 1)
    assert_equal(pairs[0][1], 0)
    var word: List[String] = ["a", "a", "a", "b"]
    var singleton = longest_common_subsequence(left[:1], word)
    assert_equal(singleton[0][1], 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
