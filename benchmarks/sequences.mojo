"""Sequence witness and length costs on deterministic inputs."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep, black_box
from std.time import perf_counter_ns
from datastructures import (
    longest_increasing_subsequence,
    increasing_subsequence_length,
)
from timing import header, report


def _input(n: Int, mode: Int, variant: Int) -> List[Int]:
    var a = List[Int](capacity=n)
    var state = UInt64(20261222 + 17 * variant)
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        var item = Int(state >> 32)
        if mode == 1:
            item = i + variant
        elif mode == 2:
            item = n - i + variant
        elif mode == 3:
            item = Int(state >> 62)
        a.append(item)
    return a^


def _validate_lis(a: List[Int]) raises:
    var indices = longest_increasing_subsequence(a)
    assert_equal(len(indices), increasing_subsequence_length(a))
    for j in range(len(indices)):
        var i = indices[j]
        assert_true(0 <= i and i < len(a))
        if j:
            assert_true(indices[j - 1] < i and a[indices[j - 1]] < a[i])
    # Partition into nonincreasing piles. Every increasing witness
    # visits at most one member of each pile, giving an upper bound.
    var piles = List[Int]()
    for x in a:
        var k = 0
        while k < len(piles) and piles[k] < x:
            k += 1
        if k == len(piles):
            piles.append(x)
        else:
            piles[k] = x
    assert_equal(len(piles), len(indices))


def _lis(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[List[Int]]()
    for v in range(2):
        var a = _input(n, mode, v)
        if mode == 1:
            var result = longest_increasing_subsequence(a)
            assert_equal(len(result), n)
            for i in range(n):
                assert_equal(result[i], i)
            assert_equal(increasing_subsequence_length(a), n)
        else:
            _validate_lis(a)
        inputs.append(a^)
    var turns = max(2, min(4096, 65536 // n))
    comptime for witness in [False, True]:
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for i in range(turns):
                var data = black_box(inputs[i % 2][:])
                comptime if witness:
                    var result = longest_increasing_subsequence(data)
                    keep(result)
                    check += len(result)
                else:
                    check += increasing_subsequence_length(data)
            report(
                label,
                n,
                "witness" if witness else "length",
                sample,
                turns,
                perf_counter_ns() - start,
                check,
            )


def main() raises:
    header()
    for n in [7, 64, 1025, 65539]:
        _lis(n, 0, "lis-random")
        _lis(n, 1, "lis-sorted")
        _lis(n, 2, "lis-reverse")
        _lis(n, 3, "lis-ties")
