"""Stable sorting and ordered query workloads."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep, black_box
from std.memory import bitcast
from std.time import perf_counter_ns
from datastructures import (
    merge_sorted_streams,
    select_rank_indices,
    count_inversions,
    InversionResult,
    SignedRadixScratch,
)
from timing import header, report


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


def _score(data: List[Int]) -> Int:
    var n = len(data)
    return (
        n + (data[0] & 65535) + (data[n // 2] & 65535) + (data[n - 1] & 65535)
    )


def _signed(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[List[Int]]()
    var scratch = SignedRadixScratch()
    scratch.reserve(n)
    for v in range(2):
        var data = _keys(n, mode, v)
        var expected = data.copy()
        sort[stable=True](expected)
        var actual = data.copy()
        scratch.sort(Span(actual))
        assert_equal(actual, expected)
        assert_equal(scratch.capacity(), n)
        inputs.append(data^)
    var turns = max(2, min(4096, 32768 // n))
    comptime for method in [0, 1, 2]:
        comptime name = "scalar" if method == 0 else "reuse" if method == 1 else "pinned"
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for j in range(turns):
                ref source = inputs[j % 2]
                keep(source)
                var values = source.copy()
                comptime if method == 0:
                    var fresh = SignedRadixScratch()
                    fresh.sort(Span(values))
                elif method == 1:
                    scratch.sort(Span(values))
                else:
                    sort[stable=True](values)
                keep(values)
                check += _score(values)
            report(
                label, n, name, sample, turns, perf_counter_ns() - start, check
            )


def _pairs(data: List[Int]) -> InversionResult:
    var count = UInt64(0)
    var order = List[Int]()
    for i in range(len(data)):
        order.append(i)
        for j in range(i):
            count += UInt64(data[j] > data[i])
    sort[stable=True](order, lambda i, j {data}: data[i] < data[j])
    return InversionResult(count, order^)


def _inversions(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[List[Int]]()
    for v in range(2):
        var data = _keys(n, mode, v)
        var calls = 0

        def compare(a: Int, b: Int) {mut calls} -> Bool:
            calls += 1
            return a < b

        var expected = _pairs(data)
        var got = count_inversions(data, compare)
        assert_equal(got.count, expected.count)
        assert_equal(got.order, expected.order)
        var bound = 0
        var width = 1
        while width < n:
            width *= 2
            bound += n
        assert_true(calls <= bound)
        inputs.append(data^)
    var turns = max(2, min(4096, 1048576 // (n * n)))
    comptime for slow in [False, True]:
        comptime name = "pairs" if slow else "scalar"
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for j in range(turns):
                ref data = inputs[j % 2]
                keep(data)
                var result = _pairs(data) if slow else count_inversions(data)
                keep(result)
                check += Int(result.count) + result.order[n // 2]
            report(
                label, n, name, sample, turns, perf_counter_ns() - start, check
            )


def _rank_sort(data: List[Int], ranks: List[Int]) -> List[Int]:
    var order = List[Int](capacity=len(data))
    for i in range(len(data)):
        order.append(i)
    sort[stable=True](order, lambda i, j {data}: data[i] < data[j])
    var result = List[Int](capacity=len(ranks))
    for k in ranks:
        result.append(order[k])
    return result^


def _rank_batch(n: Int, mode: Int, count: Int, label: StringSpan) raises:
    var inputs = List[List[Int]]()
    var ranks = List[Int]()
    for i in range(count):
        ranks.append(((i * 17) % count) * n // count)
    ranks.append(n // 2)
    ranks.append(n // 2)
    for v in range(2):
        var data = _keys(n, mode, v)
        var calls = 0

        def compare(a: Int, b: Int) {mut calls} -> Bool:
            calls += 1
            return a < b

        var expected = _rank_sort(data, ranks)
        assert_equal(select_rank_indices(data, ranks, compare), expected)
        assert_true(calls <= 1024 * n)
        assert_equal(select_rank_indices(data, ranks), expected)
        inputs.append(data^)
    var turns = max(2, min(4096, 32768 // n))
    comptime for full in [False, True]:
        comptime name = "full" if full else "scalar"
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for j in range(turns):
                ref data = inputs[j % 2]
                keep(data)
                keep(ranks)
                var result = _rank_sort(
                    data, ranks
                ) if full else select_rank_indices(data, ranks)
                keep(result)
                check += result[0] + result[len(result) - 1]
            report(
                label, n, name, sample, turns, perf_counter_ns() - start, check
            )


def _merge_score[
    linear: Bool
](streams: List[List[Int]], limit: Int) raises -> Int:
    var positions = List[Int](length=len(streams), fill=0)
    var accepted = 0
    var score = 0
    comptime if linear:
        while accepted < limit:
            var best = -1
            for s in range(len(streams)):
                if positions[s] < len(streams[s]):
                    if (
                        best < 0
                        or streams[s][positions[s]]
                        < streams[best][positions[best]]
                    ):
                        best = s
            if best < 0:
                break
            score += streams[best][positions[best]] + best + positions[best]
            positions[best] += 1
            accepted += 1
    else:

        def emit(
            x: Int, s: Int, i: Int
        ) {limit, mut accepted, mut score} -> Bool:
            if accepted == limit:
                return False
            score += x + s + i
            accepted += 1
            return True

        _ = merge_sorted_streams(streams, Span(positions), emit)
    keep(positions)
    return score + accepted


def _streams(n: Int, k: Int, partial: Bool, label: StringSpan) raises:
    var inputs = List[List[List[Int]]]()
    var limit = n // 4 if partial else n
    for v in range(2):
        var streams = List[List[Int]]()
        for s in range(k):
            var row = List[Int]()
            for i in range(s, n, k):
                row.append((i + v) // 8)
            streams.append(row^)
        assert_equal(
            _merge_score[False](streams, limit),
            _merge_score[True](streams, limit),
        )
        inputs.append(streams^)
    var turns = max(2, min(4096, 32768 // n))
    comptime for slow in [False, True]:
        comptime name = "linear" if slow else "scalar"
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for j in range(turns):
                ref data = inputs[j % 2]
                keep(data)
                check += _merge_score[slow](data, limit)
            report(
                label, n, name, sample, turns, perf_counter_ns() - start, check
            )


def main() raises:
    header()
    for n in [1, 17, 257, 4097, 65539]:
        _signed(n, 0, "radix-random")
        _signed(n, 1, "radix-ties")
        _signed(n, 2, "radix-extremes")
        _signed(n, 4, "radix-sorted")

    for n in [1, 17, 257, 1025, 4097]:
        _inversions(n, 0, "inversions-random")
        _inversions(n, 1, "inversions-ties")
        _inversions(n, 3, "inversions-descending")
        _inversions(n, 4, "inversions-ascending")

    for n in [1, 17, 257, 4097, 65539]:
        _rank_batch(n, 0, 3, "ranks-few")
        _rank_batch(n, 0, 63, "ranks-many")
        _rank_batch(n, 1, 63, "ranks-ties")

    for n in [1, 17, 257, 4097, 65539]:
        _streams(n, 1, False, "merge-one")
        _streams(n, 8, False, "merge-eight")
        _streams(n, 64, False, "merge-wide")
        _streams(n, 64, True, "merge-stop")
