"""Models for interval repair and stable grouping."""

from std.builtin.sort import partition
from std.collections import ImmSpan
from std.sys import simd_width_of
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures.sorted_operations import _merge_capacity
from datastructures import (
    RangeError,
    SelectionError,
    gather,
    inplace_merge,
    sort_subrange,
    unsorted_interval,
)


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


def _rank_window(
    source: List[Int], start: Int, end: Int, descending: Bool
) raises:
    def before(x: Int, y: Int) {descending} -> Bool:
        return x > y if descending else x < y

    def by_key(a: Job, b: Job) {descending} -> Bool:
        return (
            a.priority > b.priority if descending else a.priority < b.priority
        )

    var expected = source.copy()
    sort[stable=True](expected, before)
    var rows = _jobs(source)
    sort_subrange(rows, start, end, by_key)
    if start + 1 == end:
        var probe = source.copy()
        partition(probe, start, before)
        assert_equal(rows[start].priority, probe[start])
    var used = List[Bool](length=len(rows), fill=False)
    for i in range(len(rows)):
        var j = rows[i].index
        assert_true(0 <= j and j < len(rows))
        assert_equal(used[j], False)
        used[j] = True
        assert_equal(rows[i].priority, source[j])
        if start == end:
            assert_equal(j, i)
        elif i < start:
            assert_equal(before(expected[start], rows[i].priority), False)
        elif i >= end:
            assert_equal(before(rows[i].priority, expected[end - 1]), False)
        else:
            assert_equal(rows[i].priority, expected[i])

    if not descending:
        var data: List[Int] = [Int.max]
        data.extend(Span(source))
        data.append(Int.min)
        sort_subrange(Span(data)[1 : len(data) - 1], start, end)
        assert_equal(data[0], Int.max)
        assert_equal(data[len(data) - 1], Int.min)
        for i in range(start, end):
            assert_equal(data[1 + i], expected[i])


def test_sort_subrange_all_ranks_and_ties() raises:
    var count = 1
    for n in range(7):
        for code in range(count):
            var data = List[Int]()
            var v = code
            for _ in range(n):
                data.append(v % 3)
                v //= 3
            for i in range(n + 1):
                for j in range(i, n + 1):
                    _rank_window(data, i, j, False)
                    _rank_window(data, i, j, True)
        count *= 3
    var state = UInt64(20261222)
    for n in [17, 127, 128, 4099]:
        var data = List[Int]()
        for _ in range(n):
            state = state * 6364136223846793005 + 1442695040888963407
            data.append(Int(state >> 56))
        for i in [0, 1, n // 2, n - 2, n - 1]:
            for j in [i, i + 1, min(n, i + 17), n]:
                _rank_window(data, i, j, False)
                _rank_window(data, i, j, True)


def test_sort_subrange_atomic_rejection_and_empty() raises:
    var source: List[Int] = [Int.min, 9, 3, 5, Int.max]
    var data = source.copy()
    var calls = 0

    def before(a: Int, b: Int) {mut calls} -> Bool:
        calls += 1
        return a < b

    for interval in [
        (Int.min, 0),
        (-1, 4),
        (0, 6),
        (5, 3),
        (0, Int.max),
        (6, 6),
    ]:
        with assert_raises(error=SelectionError.invalid_interval):
            sort_subrange(data, interval[0], interval[1], before)
        assert_equal(data, source)
        assert_equal(calls, 0)
    for i in range(len(data) + 1):
        sort_subrange(data, i, i, before)
        assert_equal(data, source)
        assert_equal(calls, 0)


@fieldwise_init
struct Parcel(Movable):
    var index: Int
    var payload: String
    var drops: ArcPointer[List[Int]]

    def __deinit__(deinit self):
        self.drops[][self.index] += 1


def _group(a: Parcel, b: Parcel) -> Bool:
    return a.index % 7 < b.index % 7


def _parcels(n: Int, drops: ArcPointer[List[Int]]) -> List[Parcel]:
    var data = List[Parcel]()
    for i in range(n):
        data.append(Parcel(i, String(i), drops.copy()))
    return data^


def test_sort_subrange_move_only_and_edge_work() raises:
    var drops = ArcPointer[List[Int]](List[Int](length=140, fill=0))
    var items = _parcels(140, drops)
    sort_subrange(items, 13, 114, _group)
    for i in range(len(items)):
        assert_equal(items[i].payload, String(items[i].index))
        if 13 <= i and i < 114:
            assert_equal(items[i].index % 7, i // 20)
        assert_equal(drops[][i], 0)
    items.clear()
    assert_equal(drops[], List[Int](length=140, fill=1))

    var data = List[Int]()
    for i in range(4099):
        data.append(4099 - i)
    var calls = 0

    def before(a: Int, b: Int) {mut calls} -> Bool:
        calls += 1
        return a < b

    sort_subrange(data, 0, 1, before)
    assert_equal(data[0], 1)
    assert_equal(calls, len(data) - 1)
    calls = 0
    sort_subrange(data, len(data) - 1, len(data), before)
    assert_equal(data[len(data) - 1], 4099)
    assert_equal(calls, len(data) - 1)


def test_gather_all_membership_masks_and_pivots() raises:
    for n in range(11):
        for mask in range(1 << n):
            var source: List[Job] = [Job(0, -1)]
            for i in range(n):
                source.append(Job((mask >> i) & 1, i))
            source.append(Job(1, -2))
            for pivot in range(n + 1):
                var before = List[Job]()
                var matching = List[Job]()
                var after = List[Job]()
                for i in range(n):
                    if source[i + 1].priority:
                        matching.append(source[i + 1].copy())
                    elif i < pivot:
                        before.append(source[i + 1].copy())
                    else:
                        after.append(source[i + 1].copy())
                var expected = before.copy()
                expected.extend(Span(matching))
                expected.extend(Span(after))

                var calls = List[Int]()

                def selected(job: Job) {mut calls} -> Bool:
                    calls.append(job.index)
                    return job.priority == 1

                var actual = source.copy()
                var window = Span(actual)[1 : n + 1]
                var (lo, hi) = gather(window, pivot, selected)
                assert_equal(lo, len(before))
                assert_equal(hi, lo + len(matching))
                assert_true(lo <= pivot and pivot <= hi)
                _same_jobs(window, expected)
                assert_equal(actual[0].index, -1)
                assert_equal(actual[n + 1].index, -2)
                assert_equal(len(calls), n)
                for i in range(n):
                    assert_equal(calls[i], i)


def test_gather_rollback_and_move_only() raises:
    var source = _jobs([0, 1, 1, 0])
    var data = source.copy()
    var calls = 0

    def selected(job: Job) {mut calls} -> Bool:
        calls += 1
        return job.priority == 1

    for bad in [Int.min, -1, 5, Int.max]:
        with assert_raises(error=RangeError.invalid_pivot):
            _ = gather(data, bad, selected)
        _same_jobs(data, source)
        assert_equal(calls, 0)

    var drops = ArcPointer[List[Int]](List[Int](length=10, fill=0))
    var items = _parcels(10, drops)
    var bounds = gather(items, 5, lambda x: x.index % 3 == 0)
    assert_equal(bounds, (3, 7))
    var order: List[Int] = [1, 2, 4, 0, 3, 6, 9, 5, 7, 8]
    for i in range(10):
        assert_equal(items[i].index, order[i])
        assert_equal(items[i].payload, String(order[i]))
        assert_equal(drops[][i], 0)
    items.clear()
    assert_equal(drops[], List[Int](length=10, fill=1))


def _merge_model(keys: List[Int], pivot: Int, reverse: Bool) raises:
    def before(a: Job, b: Job) {reverse} -> Bool:
        return a.priority > b.priority if reverse else a.priority < b.priority

    var expected = _jobs(keys)
    sort[stable=True](expected, before)
    var model = List[Job]()
    for group in range(3):
        var key = 2 - group if reverse else group
        for i in range(len(keys)):
            if keys[i] == key:
                model.append(Job(key, i))
    _same_jobs(expected, model)
    var data = _jobs(keys)
    sort[stable=True](Span(data)[:pivot], before)
    sort[stable=True](Span(data)[pivot:], before)
    inplace_merge(data, pivot, before)
    _same_jobs(data, model)


def test_inplace_merge_all_ternary_run_splits() raises:
    var count = 1
    var cases = 0
    for n in range(9):
        for code in range(count):
            var keys = List[Int]()
            var v = code
            for _ in range(n):
                keys.append(v % 3)
                v //= 3
            for pivot in range(n + 1):
                _merge_model(keys, pivot, False)
                _merge_model(keys, pivot, True)
                cases += 1
        count *= 3
    assert_equal(cases, 83653)


def test_inplace_merge_skew_and_capacity() raises:
    for n in [2, 3, 32, 257, 65539]:
        for pivot in [0, 1, n // 2, n - 1, n]:
            var data = List[Int]()
            for i in range(pivot):
                data.append(n - pivot + i)
            for i in range(n - pivot):
                data.append(i)
            var calls = 0

            def before(a: Int, b: Int) {mut calls} -> Bool:
                calls += 1
                return a < b

            var allocated = _merge_capacity(data, pivot, before)
            assert_equal(allocated, min(pivot, n - pivot))
            assert_true(calls <= n)
            for i in range(n):
                assert_equal(data[i], i)
            calls = 0
            assert_equal(_merge_capacity(data, pivot, before), 0)
            assert_equal(calls, Int(pivot != 0 and pivot != n))
    var guarded: List[Int] = [Int.max, 1, 4, 2, 3, 5, Int.min]
    inplace_merge(Span(guarded)[1:6], 2)
    assert_equal(guarded, [Int.max, 1, 2, 3, 4, 5, Int.min])


def _merge_parcels(order: List[Int], cut: Int) raises:
    var drops = ArcPointer[List[Int]](List[Int](length=9, fill=0))
    var data = List[Parcel]()
    for i in order:
        data.append(Parcel(i, String(i), drops.copy()))
    for bad in [Int.min, -1, 10, Int.max]:
        with assert_raises(error=RangeError.invalid_pivot):
            inplace_merge(data, bad, _group)
        for i in range(9):
            assert_equal(data[i].index, order[i])
    inplace_merge(data, cut, _group)
    var expected: List[Int] = [0, 7, 1, 8, 2, 3, 4, 5, 6]
    for i in range(9):
        assert_equal(data[i].index, expected[i])
        assert_equal(data[i].payload, String(expected[i]))
        assert_equal(drops[][i], 0)
    data.clear()
    assert_equal(drops[], List[Int](length=9, fill=1))


def test_inplace_merge_movable_both_directions() raises:
    _merge_parcels([0, 1, 2, 7, 8, 3, 4, 5, 6], 3)
    _merge_parcels([0, 1, 2, 3, 4, 5, 6, 7, 8], 7)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
