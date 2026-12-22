"""Tagged stability, exact ordering and reuse checks."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.memory import bitcast
from std.collections import BinaryHeap
from datastructures import (
    merge_sorted_streams,
    select_rank_indices,
    count_inversions,
    SignedRadixScratch,
    OrderingError,
)
from datastructures.ordering import _radix_pass


@fieldwise_init
struct _Row(Copyable, Movable):
    var key: Int
    var tag: Int


def _keys(n: Int, mode: Int, v: Int) -> List[Int]:
    var a = List[Int](capacity=n)
    var state = UInt64(20261222 + 17 * v)
    var ends: List[Int] = [Int.min, 0, Int.max, -1, 1, Int.min + 1, Int.max - 1]
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        if mode == 0:
            a.append(Int(bitcast[.int64](state)))
        elif mode == 1:
            a.append(Int(state >> 61) - 4)
        elif mode == 2:
            a.append(ends[(i + v) % len(ends)])
        elif mode == 3:
            a.append(n - i)
        else:
            a.append(i // 3)
    return a^


def test_signed_radix_stability() raises:
    var scratch = SignedRadixScratch()
    assert_equal(scratch.capacity(), 0)
    with assert_raises(error=OrderingError.invalid_capacity()):
        scratch.reserve(-1)
    with assert_raises(error=OrderingError.invalid_capacity()):
        scratch.reserve(Int.max)
    scratch.reserve(65539)
    var reserved = scratch.capacity()
    for n in [0, 1, 2, 7, 31, 256, 257, 4097, 65539, 17]:
        for mode in range(5):
            var data = _keys(n, mode, 1)
            var rows = List[_Row]()
            rows.append(_Row(0, -1))
            for i in range(n):
                rows.append(_Row(data[i], i))
            rows.append(_Row(0, -2))
            var expected = rows.copy()
            sort[stable=True](expected[1 : n + 1], lambda a, b: a.key < b.key)
            var calls = 0

            def project(row: _Row) {mut calls} -> Int:
                calls += 1
                return row.key

            scratch.sort(rows[1 : n + 1], project)
            assert_equal(calls, n if n > 1 else 0)
            for i in range(n + 2):
                assert_equal(rows[i].key, expected[i].key)
                assert_equal(rows[i].tag, expected[i].tag)
            scratch.sort(Span(data))
            for i in range(n):
                assert_equal(data[i], expected[i + 1].key)
            assert_equal(scratch.capacity(), reserved)
    scratch.release()
    assert_equal(scratch.capacity(), 0)


def test_radix_byte_passes() raises:
    var values = _keys(257, 2, 0)
    values.extend(_keys(512, 0, 1))
    var normalized = List[UInt64]()
    var order = List[Int]()
    for i in range(len(values)):
        normalized.append(UInt64(values[i]) ^ UInt64(0x8000000000000000))
        order.append(i)
    var next_order = order.copy()
    var mask = UInt64(0)
    for p in range(8):
        mask = (mask << 8) | 255
        _radix_pass(normalized, order, Span(next_order), p)
        var expected = order.copy()
        sort[stable=True](
            expected,
            lambda i, j {normalized, mask}: (normalized[i] & mask)
            < (normalized[j] & mask),
        )
        assert_equal(next_order, expected)
        swap(order, next_order)
    for i in range(1, len(order)):
        assert_true(values[order[i - 1]] <= values[order[i]])


@fieldwise_init
struct _Ticket(Movable):
    var value: Int
    var payload: List[String]


def test_radix_move_only() raises:
    var tickets = List[_Ticket]()
    for i in range(97):
        tickets.append(_Ticket(i % 3, [String(i)]))
    var scratch = SignedRadixScratch()
    scratch.sort(Span(tickets), lambda t: t.value)
    var j = 0
    for k in range(3):
        for i in range(k, 97, 3):
            assert_equal(tickets[j].payload[0], String(i))
            j += 1


def test_inversions_exhaustive() raises:
    var count = 1
    for n in range(10):
        for code in range(count):
            var data = List[Int]()
            var v = code
            var expected = UInt64(0)
            var order = List[Int]()
            for i in range(n):
                var x = v % 3
                v //= 3
                for y in data:
                    expected += UInt64(y > x)
                data.append(x)
                order.append(i)
            sort[stable=True](order, lambda i, j {data}: data[i] < data[j])
            var result = count_inversions(data, limit=expected)
            assert_equal(result.count, expected)
            assert_equal(result.order, order)
            if expected:
                with assert_raises(error=OrderingError.count_overflow()):
                    _ = count_inversions(data, limit=expected - 1)
        count *= 3


def test_inversion_large_and_custom() raises:
    var n = 65539
    var data = _keys(n, 3, 1)
    var original = data.copy()
    var result = count_inversions(data)
    assert_equal(result.count, UInt64(n * (n - 1) // 2))
    assert_equal(data, original)
    for i in range(n):
        assert_equal(result.order[i], n - 1 - i)
    data.reverse()
    assert_equal(count_inversions(data, limit=0).count, UInt64(0))
    var words: List[String] = ["a", "c", "b", "b"]
    var calls = 0

    def descending(a: String, b: String) {mut calls} -> Bool:
        calls += 1
        return a > b

    var answer = count_inversions(words, descending)
    var expected: List[Int] = [1, 2, 3, 0]
    assert_equal(answer.order, expected)
    assert_equal(answer.count, UInt64(3))
    assert_true(calls <= 8)


def test_rank_indices_repeated() raises:
    for n in [0, 1, 2, 7, 17, 257, 4097, 65539]:
        for mode in range(5):
            var data = _keys(n, mode, 1)
            var held = data.copy()
            var order = List[Int]()
            var ranks = List[Int]()
            for i in range(n):
                order.append(i)
                if i < 37:
                    ranks.append((i * 179 + 11) % n)
            if n:
                ranks.append(n - 1)
                ranks.append(0)
                ranks.append(n // 2)
                ranks.append(n // 2)
            sort[stable=True](order, lambda i, j {data}: data[i] < data[j])
            var got = select_rank_indices(data, ranks)
            assert_equal(len(got), len(ranks))
            for i in range(len(ranks)):
                assert_equal(got[i], order[ranks[i]])
            assert_equal(data, held)
    var words: List[String] = ["b", "a", "b", "d", "a"]
    var requests: List[Int] = [2, 0, 3, 2, 1, 4]
    var expected: List[Int] = [2, 3, 1, 2, 0, 4]
    assert_equal(
        select_rank_indices(words, requests, lambda x, y: x > y), expected
    )


def test_rank_indices_rejection_and_budget() raises:
    var calls = 0

    def less(x: Int, y: Int) {mut calls} -> Bool:
        calls += 1
        return x < y

    var data = _keys(4097, 1, 0)
    var ranks = List[Int]()
    assert_equal(len(select_rank_indices(data, ranks, less)), 0)
    ranks.append(0)
    with assert_raises(error=OrderingError.invalid_rank(0)):
        _ = select_rank_indices(data[:0], ranks, less)
    ranks.append(-1)
    with assert_raises(error=OrderingError.invalid_rank(1)):
        _ = select_rank_indices(data, ranks, less)
    ranks[1] = len(data)
    with assert_raises(error=OrderingError.invalid_rank(1)):
        _ = select_rank_indices(data, ranks, less)
    assert_equal(calls, 0)
    ranks[1] = len(data) // 2
    ranks.append(len(data) - 1)
    var got = select_rank_indices(data, ranks, less)
    var once = calls
    assert_true(once > 0 and once < 100 * len(data))
    for _ in range(4096):
        ranks.append(len(data) // 2)
    calls = 0
    var repeated = select_rank_indices(data, ranks, less)
    assert_equal(calls, once)
    for i in range(3, len(repeated)):
        assert_equal(repeated[i], got[1])


def test_merge_every_cancellation() raises:
    for k in [0, 1, 2, 7, 17, 64]:
        var streams = List[List[Int]]()
        var expected = List[Int]()
        for s in range(k):
            var row = List[Int]()
            for i in range((7 * s + 3) % 11):
                row.append((i + s) % 5)
            sort(row)
            for i in range(len(row)):
                expected.append(100 * s + i)
            streams.append(row^)

        def less(a: Int, b: Int) {streams} -> Bool:
            return streams[a // 100][a % 100] < streams[b // 100][b % 100]

        sort[stable=True](expected, less)
        var heap = BinaryHeap[Int]()
        for s in range(k):
            for i in range(len(streams[s])):
                heap.push(-(streams[s][i] * 10000 + 100 * s + i))
        for index in expected:
            assert_equal((-heap.pop()) % 10000, index)
        for limit in range(len(expected) + 1):
            var at = List[Int](length=k, fill=0)
            var seen = List[Int]()
            var rejected = -1

            def until(
                x: Int, s: Int, i: Int
            ) {limit, mut seen, mut rejected} -> Bool:
                if len(seen) == limit:
                    rejected = s * 100 + i
                    return False
                seen.append(s * 100 + i)
                return True

            var complete = merge_sorted_streams(streams, Span(at), until)
            assert_equal(complete, limit == len(expected))
            if not complete:
                assert_equal(rejected, expected[limit])
            var counts = List[Int](length=k, fill=0)
            for j in range(limit):
                counts[expected[j] // 100] += 1
            assert_equal(at, counts)

            def rest(x: Int, s: Int, i: Int) {mut seen} -> Bool:
                seen.append(s * 100 + i)
                return True

            assert_true(merge_sorted_streams(streams, Span(at), rest))
            assert_equal(seen, expected)
            for s in range(k):
                assert_equal(at[s], len(streams[s]))


def test_merge_invalid_and_custom() raises:
    var streams: List[List[String]] = [["z", "b"], [], ["z", "y", "b"]]
    var at: List[Int] = [0, 0, 0]
    var trace = List[String]()

    def collect(x: String, s: Int, i: Int) {mut trace} -> Bool:
        trace.append(x + String(s))
        return True

    with assert_raises(error=OrderingError.position_count()):
        _ = merge_sorted_streams(streams, at[:2], collect)
    for pos in [-1, 1, Int.max]:
        at[1] = pos
        with assert_raises(error=OrderingError.invalid_position(1)):
            _ = merge_sorted_streams(streams, Span(at), collect)
        assert_equal(at[1], pos)
        assert_equal(len(trace), 0)
    at[1] = 0
    var calls = 0

    def descending(x: String, y: String) {mut calls} -> Bool:
        calls += 1
        return x > y

    assert_true(merge_sorted_streams(streams, Span(at), collect, descending))
    var expected: List[String] = ["z0", "z2", "y2", "b0", "b2"]
    assert_equal(trace, expected)
    assert_true(calls > 0 and calls <= 20)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
