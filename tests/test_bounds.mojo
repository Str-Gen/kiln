"""Exact boundaries by linear walks and membership by Span.binary_search_by."""

from std.bit import log2_floor
from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    FlatMap,
    FlatSet,
    equal_range,
    lower_bound,
    upper_bound,
)


def _check(values: ImmSpan[Int, _], q: Int, reverse: Bool) raises:
    def less(a: Int, b: Int) {reverse} -> Bool:
        return a > b if reverse else a < b

    var begin = 0
    var end = 0
    for value in values:
        begin += Int(less(value, q))
        end += Int(not less(q, value))
    assert_equal(lower_bound(values, q, less), begin)
    assert_equal(upper_bound(values, q, less), end)
    var (left, right) = equal_range(values, q, less)
    assert_equal(left, begin)
    assert_equal(right, end)
    if not reverse:
        assert_equal(lower_bound(values, q), begin)
        assert_equal(upper_bound(values, q), end)
        var (lo, hi) = equal_range(values, q)
        assert_equal(lo, begin)
        assert_equal(hi, end)

    def compare(x: Int) {q, less} -> Int:
        if less(x, q):
            return -1
        return 1 if less(q, x) else 0

    var hit = values.binary_search_by(compare)
    assert_equal(Bool(hit), begin < end)
    if hit:
        assert_true(begin <= hit.value() and hit.value() < end)
        assert_equal(values[hit.value()], q)


def _extend(mut data: List[Int], start: Int) raises:
    var backwards = data.copy()
    backwards.reverse()
    for q in range(-3, 4):
        _check(data, q, False)
        _check(backwards, q, True)
    if len(data) < 8:
        for i in range(start, 3):
            data.append(2 * i - 2)
            _extend(data, i)
            _ = data.pop()


def test_exhaustive_runs_and_gaps() raises:
    var data = List[Int]()
    _extend(data, 0)


def test_extrema_guarded_subspan() raises:
    var data = [42, Int.min, Int.min, -1, 0, Int.max, Int.max, -7]
    for q in [Int.min, Int.min + 1, -1, 0, 1, Int.max - 1, Int.max]:
        _check(Span(data)[1:7], q, False)
        _check(Span(data)[3:3], q, False)
    assert_equal(data[0], 42)
    assert_equal(data[7], -7)


@fieldwise_init
struct Event(Movable):
    var timestamp: Int
    var topic: String


def test_projected_payload_and_equivalence() raises:
    var events: List[Event] = [
        Event(11, "a"),
        Event(11, "b"),
        Event(14, "c"),
        Event(21, "d"),
    ]
    var (lo, hi) = equal_range(events, 11, key=lambda e: e.timestamp)
    assert_equal(lo, 0)
    assert_equal(hi, 2)
    assert_equal(lower_bound(events, 14, key=lambda e: e.timestamp), 2)
    assert_equal(upper_bound(events, 14, key=lambda e: e.timestamp), 3)
    var unit = 10

    def before(a: Int, b: Int) {unit} -> Bool:
        return a // unit < b // unit

    var (start, end) = equal_range(
        events, 19, key=lambda e: e.timestamp, less=before
    )
    assert_equal(start, 0)
    assert_equal(end, 3)
    assert_equal(
        upper_bound(events, 19, key=lambda e: e.timestamp, less=before), 3
    )
    assert_equal(
        lower_bound(events, 19, key=lambda e: e.timestamp, less=before), 0
    )
    var delta = 2
    var (a, b) = equal_range(
        events, 13, key=lambda e {delta}: e.timestamp + delta
    )
    assert_equal(a, 0)
    assert_equal(b, 2)
    assert_equal(events[1].topic, "b")


def test_borrow_move_only_keys() raises:
    var events: List[Event] = [Event(4, "a"), Event(2, "b"), Event(2, "c")]
    var query = Event(2, "probe")

    def before(a: Event, b: Event) -> Bool:
        return a.timestamp > b.timestamp

    var (lo, hi) = equal_range(events, query, before)
    assert_equal(lo, 1)
    assert_equal(hi, 3)
    assert_equal(lower_bound(events, query, before), lo)
    assert_equal(upper_bound(events, query, before), hi)
    assert_equal(query.topic, "probe")


def test_logarithmic_comparison_budget() raises:
    for exponent in range(18):
        var n = 1 << exponent
        var data = List[Int](capacity=n)
        for i in range(n):
            data.append(2 * i)
        var calls = 0

        def before(a: Int, b: Int) {mut calls} -> Bool:
            calls += 1
            return a < b

        for q in [-1, 0, n // 2, n, 2 * n - 1, 2 * n]:
            var limit = log2_floor(n) + 1
            calls = 0
            var lo = lower_bound(data, q, before)
            assert_true(calls > 0 and calls <= limit)
            calls = 0
            var hi = upper_bound(data, q, before)
            assert_true(calls > 0 and calls <= limit)
            calls = 0
            var (left, right) = equal_range(data, q, before)
            # A unique hit needs at most two probes after lower_bound.
            assert_true(calls <= limit + 2)
            assert_equal(left, lo)
            assert_equal(right, hi)


def test_equal_run_bracketing() raises:
    for exponent in range(16):
        var m = 1 << exponent
        for size in [m - 1, m, m + 1]:
            for suffix in [0, 1, 2 * m]:
                var data = List[Int](length=3 + size + suffix, fill=2)
                for i in range(3):
                    data[i] = 0
                for i in range(size):
                    data[i + 3] = 1
                var calls = 0
                var keys = 0

                def before(x: Int, y: Int) {mut calls} -> Bool:
                    calls += 1
                    return x < y

                def project(x: Int) {mut keys} -> Int:
                    keys += 1
                    return x

                var (lo, hi) = equal_range(data, 1, key=project, less=before)
                assert_equal(lo, 3)
                assert_equal(hi, 3 + size)
                assert_equal(calls, keys)
                var limit = log2_floor(len(data)) + 1
                # Candidate, neighbor and last, then j doubling probes
                # and a bracket with fewer than 2^(j-1) unknown entries.
                var extra = 1 + size
                if size >= 2:
                    var j = log2_floor(size - 1) + 1
                    extra = 3 + j + (j - 1)
                assert_true(calls <= limit + extra)
        var same = List[Int](length=m, fill=0)
        _check(same, 0, False)
        _check(same, 1, False)


def test_flat_views_and_snapshots() raises:
    var keys = FlatSet[Int]()
    var entries = FlatMap[Int, String]()
    for x in [9, 3, 7, 3, 1]:
        _ = keys.insert(x)
        _ = entries.insert_or_assign(x, String(x))
    for q in range(11):
        var (lo, hi) = equal_range(keys.values_view(), q)
        var (a, b) = equal_range(entries.entries_view(), q, key=lambda e: e.key)
        assert_equal(a, lo)
        assert_equal(b, hi)
        var lower = keys.lower_bound(q)
        var upper = entries.upper_bound(q)
        assert_equal(Bool(lower), lo < len(keys))
        assert_equal(Bool(upper), hi < len(entries))
        if lower:
            assert_equal(lower.value(), keys.values_view()[lo])
        if upper:
            assert_equal(upper.value().key, entries.entries_view()[hi].key)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
