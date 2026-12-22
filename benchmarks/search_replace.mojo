"""Prefix and sequence search workloads. See docs/search-replace.md."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep, black_box
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import (
    rotation_offsets,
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


def _rotations(a: ImmSpan[Int, _], b: ImmSpan[Int, _]) -> List[Int]:
    var out_data = List[Int]()
    for k in range(len(a)):
        var equal = True
        for i in range(len(a)):
            var j = i + k
            if j >= len(a):
                j -= len(a)
            if a[j] != b[i]:
                equal = False
                break
        if equal:
            out_data.append(k)
    return out_data^


def _rotation_time(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[List[Int]]()
    var targets = List[List[Int]]()
    for v in range(2):
        var a = _symbols(n, mode, v)
        var b = List[Int]()
        for j in range(n):
            b.append(a[(j + n // 3 + v) % n])
        if mode == 0 and v:
            b[n - 1] = -1
        var calls = 0

        def compare(x: Int, y: Int) {mut calls} -> Bool:
            calls += 1
            return x == y

        var expected = _rotations(a, b)
        assert_equal(rotation_offsets(a, b, compare), expected)
        assert_true(calls <= 6 * n - 2)
        assert_equal(rotation_offsets(a, b), expected)
        inputs.append(a^)
        targets.append(b^)
    var turns = max(2, min(4096, 65536 // n))
    if mode:
        turns = max(2, min(turns, 1048576 // (n * n)))
    comptime for slow in [False, True]:
        comptime name = "literal" if slow else "scalar"
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for j in range(turns):
                var a = black_box(inputs[j % 2][:])
                var b = black_box(targets[j % 2][:])
                var offsets = _rotations(a, b) if slow else rotation_offsets(
                    a, b
                )
                keep(offsets)
                check += len(offsets)
                if offsets:
                    check += offsets[0] + offsets[len(offsets) - 1]
            report(
                label, n, name, sample, turns, perf_counter_ns() - start, check
            )


def main() raises:
    header()
    for n in [1, 17, 257, 1025, 4097]:
        _prefixes(n, 0, "z-four")
        _prefixes(n, 1, "z-equal")
        _prefixes(n, 5, "z-period")

    for n in [5, 65, 255, 1025, 4095]:
        _rotation_time(n, 0, "rotation-four")
        _rotation_time(n, 1, "rotation-equal")
        _rotation_time(n, 5, "rotation-period")
