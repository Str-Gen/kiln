"""Prefix and sequence search workloads. See docs/search-replace.md."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep, black_box
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import (
    z_array,
)
from timing import header, report


def _symbols(n: Int, mode: Int, v: Int) -> List[Int]:
    var data = List[Int](capacity=n)
    var state = UInt64(20261222 + 17 * v)
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        if mode == 0:
            data.append(Int(state >> 62))
        else:
            data.append(v + (i + v) % mode)
    return data^


def _literal(data: ImmSpan[Int, _]) -> List[Int]:
    var lengths = List[Int](length=len(data), fill=0)
    for i in range(len(data)):
        var j = 0
        while j < len(data) - i and data[j] == data[i + j]:
            j += 1
        lengths[i] = j
    return lengths^


def _prefixes(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[List[Int]]()
    for v in range(2):
        var data = _symbols(n, mode, v)
        var calls = 0

        def compare(a: Int, b: Int) {mut calls} -> Bool:
            calls += 1
            return a == b

        var expected = _literal(data)
        assert_equal(z_array(data, compare), expected)
        assert_true(calls <= 2 * (n - 1))
        assert_equal(z_array(data), expected)
        inputs.append(data^)
    comptime for slow in [False, True]:
        comptime name = "literal" if slow else "scalar"
        var turns = max(2, min(4096, 65536 // n))
        if mode:
            turns = max(2, min(turns, 1048576 // (n * n)))
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for j in range(turns):
                var data = black_box(inputs[j % 2][:])
                var lengths = _literal(data) if slow else z_array(data)
                keep(lengths)
                check += lengths[0] + lengths[n // 2] + lengths[n - 1]
            report(
                label, n, name, sample, turns, perf_counter_ns() - start, check
            )


def main() raises:
    header()
    for n in [1, 17, 257, 1025, 4097]:
        _prefixes(n, 0, "z-four")
        _prefixes(n, 1, "z-equal")
        _prefixes(n, 5, "z-period")
