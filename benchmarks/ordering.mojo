"""Stable sorting and ordered query workloads."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep, black_box
from std.memory import bitcast
from std.time import perf_counter_ns
from datastructures import (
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


def main() raises:
    header()
    for n in [1, 17, 257, 4097, 65539]:
        _signed(n, 0, "radix-random")
        _signed(n, 1, "radix-ties")
        _signed(n, 2, "radix-extremes")
        _signed(n, 4, "radix-sorted")
