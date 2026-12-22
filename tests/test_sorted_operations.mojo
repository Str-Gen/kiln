"""Models for interval repair and stable grouping."""

from std.collections import ImmSpan
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import unsorted_interval


def _repair_model(data: List[Int], descending: Bool) raises:
    def before(x: Int, y: Int) {descending} -> Bool:
        return x > y if descending else x < y

    var n = len(data)
    var expected = data.copy()
    sort[stable=True](expected, before)
    var shortest = n + 1
    var best = (-1, -1)
    for i in range(n + 1):
        for j in range(i, n + 1):
            var candidate = data.copy()
            sort[stable=True](Span(candidate)[i:j], before)
            if candidate == expected and j - i < shortest:
                best = (i, j)
                shortest = j - i
    var actual = unsorted_interval(data, before)
    assert_equal(actual, best)
    if not descending:
        assert_equal(unsorted_interval(data), best)


def _all_permutations(mut data: List[Int], start: Int) raises -> Int:
    if start == len(data):
        _repair_model(data, False)
        _repair_model(data, True)
        return 1
    var count = 0
    for i in range(start, len(data)):
        var saved = data[i]
        data[i] = data[start]
        data[start] = saved
        count += _all_permutations(data, start + 1)
        data[start] = data[i]
        data[i] = saved
    return count


def test_repair_shortest_by_exhaustive_stable_sort() raises:
    var total = 0
    for n in range(8):
        var data = List[Int]()
        for i in range(n):
            data.append(i)
        total += _all_permutations(data, 0)
    assert_equal(total, 5914)
    var count = 1
    for n in range(7):
        for code in range(count):
            var data = List[Int]()
            var v = code
            for _ in range(n):
                data.append(v % 3)
                v //= 3
            _repair_model(data, False)
            _repair_model(data, True)
        count *= 3


@fieldwise_init
struct Job(Copyable, Equatable, Movable):
    var priority: Int
    var index: Int

    def __eq__(self, other: Self) -> Bool:
        return self.priority == other.priority and self.index == other.index


def _earlier(a: Job, b: Job) -> Bool:
    return a.priority < b.priority


def _jobs(keys: List[Int]) -> List[Job]:
    var data = List[Job]()
    for i in range(len(keys)):
        data.append(Job(keys[i], i))
    return data^


def _same_jobs(actual: ImmSpan[Job, _], expected: ImmSpan[Job, _]) raises:
    assert_equal(len(actual), len(expected))
    for i in range(len(actual)):
        assert_equal(actual[i].priority, expected[i].priority)
        assert_equal(actual[i].index, expected[i].index)


def test_repair_stable_boundary_ties_and_cost() raises:
    var items = _jobs([0, 1, 2, 2, 5, 5, 3, 1, 3, 5, 6])
    var actual = unsorted_interval(items, _earlier)
    assert_equal(actual, (2, 9))
    var expected = items.copy()
    sort[stable=True](expected, _earlier)
    sort[stable=True](Span(items)[2:9], _earlier)
    _same_jobs(items, expected)
    for n in [2, 3, 17, 256, 4099]:
        var data = List[Int]()
        for i in range(n):
            data.append(i)
        var calls = 0

        def before(a: Int, b: Int) {mut calls} -> Bool:
            calls += 1
            return a < b

        assert_equal(unsorted_interval(data, before), (0, 0))
        assert_equal(calls, n - 1)
        data[0] = Int.max
        data[n - 1] = Int.min
        calls = 0
        assert_equal(unsorted_interval(data, before), (0, n))
        assert_true(calls <= 4 * n)


def _compare_widths(data: ImmSpan[Int, _]) raises:
    var expected = unsorted_interval(data)
    comptime for width in [1, 2, 4, simd_width_of[Int]()]:
        assert_equal(unsorted_interval[width=width](data), expected)


def test_repair_offsets_tails_and_cross_block_inversions() raises:
    comptime w = simd_width_of[Int]()
    for pad in range(w):
        for n in range(3 * w + 3):
            var data = List[Int](length=n + pad + 1, fill=Int.max)
            for i in range(n):
                data[pad + i] = i // 2
            data[n + pad] = Int.min
            var window = Span(data)[pad : pad + n]
            _compare_widths(window)
            for i in range(n):
                for j in range(i + 1, n):
                    window[i] = Int.max
                    window[j] = Int.min
                    _compare_widths(window)
                    window[i] = i // 2
                    window[j] = j // 2
    var state = UInt64(20261222)
    for n in [257, 4099]:
        var data = List[Int]()
        for _ in range(n):
            state = state * 6364136223846793005 + 1442695040888963407
            data.append(Int(state >> 56))
        _compare_widths(data)
        sort(data)
        _compare_widths(data)
        data[n // 2] = Int.min
        _compare_widths(data)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
