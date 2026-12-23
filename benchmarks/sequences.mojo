"""Sequence witness and length costs on deterministic inputs."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep, black_box
from std.time import perf_counter_ns
from datastructures import (
    edit_script,
    EditKind,
    levenshtein_distance,
    levenshtein_within,
    longest_common_subsequence,
    common_subsequence_length,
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


def _strings(n: Int, mode: Int, v: Int) -> Tuple[List[Int], List[Int]]:
    var a = _input(n, 3, v)
    var b = _input(7 if mode == 2 else n, 3, 2 + v)
    if mode == 1:
        for i in range(len(b)):
            b[i] = a[i]
        b[n // 2] = (b[n // 2] + 1 + v) % 4
    elif mode == 3:
        for i in range(n):
            b[i] += 4
    return (a^, b^)


def _common_check(a: List[Int], b: List[Int]) raises:
    var pairs = longest_common_subsequence(a, b)
    assert_equal(len(pairs), common_subsequence_length(a, b))
    var x = -1
    var y = -1
    for i in range(len(pairs)):
        var u = pairs[i][0]
        var v = pairs[i][1]
        assert_true(x < u and u < len(a) and y < v and v < len(b))
        assert_equal(a[u], b[v])
        x = u
        y = v
    # Suffix length check on the full table.
    var stride = len(b) + 1
    var cells = List[Int](length=(len(a) + 1) * stride, fill=0)
    for i in range(len(a) - 1, -1, -1):
        for j in range(len(b) - 1, -1, -1):
            var p = i * stride + j
            cells[p] = max(cells[p + 1], cells[p + stride])
            if a[i] == b[j]:
                cells[p] = max(cells[p], cells[p + stride + 1] + 1)
    assert_equal(cells[0], len(pairs))


def _common(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[Tuple[List[Int], List[Int]]]()
    for v in range(2):
        var pair = _strings(n, mode, v)
        _common_check(pair[0], pair[1])
        inputs.append(pair^)
    var turns = max(2, min(4096, 262144 // n // len(inputs[0][1])))
    comptime for witness in [False, True]:
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for i in range(turns):
                ref data = inputs[i % 2]
                var a = black_box(data[0][:])
                var b = black_box(data[1][:])
                comptime if witness:
                    var result = longest_common_subsequence(a, b)
                    keep(result)
                    check += len(result)
                else:
                    check += common_subsequence_length(a, b)
            report(
                label,
                n,
                "witness" if witness else "length",
                sample,
                turns,
                perf_counter_ns() - start,
                check,
            )


def _edit_check(a: List[Int], b: List[Int]) raises -> Int:
    var stride = len(b) + 1
    var cells = List[Int](length=(len(a) + 1) * stride, fill=0)
    for i in range(len(a), -1, -1):
        for j in range(len(b), -1, -1):
            var p = i * stride + j
            if i == len(a):
                cells[p] = len(b) - j
            elif j == len(b):
                cells[p] = len(a) - i
            else:
                var cost = 0 if a[i] == b[j] else 1
                cells[p] = min(
                    1 + min(cells[p + 1], cells[p + stride]),
                    cost + cells[p + 1 + stride],
                )
    var d = cells[0]
    assert_equal(levenshtein_distance(a, b), d)
    assert_equal(levenshtein_within(a, b, d).or_else(-1), d)
    if d:
        assert_true(not levenshtein_within(a, b, d - 1))
    return d


def _distance(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[Tuple[List[Int], List[Int]]]()
    for v in range(2):
        var pair = _strings(n, mode, v)
        var d = _edit_check(pair[0], pair[1])
        assert_equal(
            levenshtein_within(pair[0], pair[1], 3).or_else(-1),
            d if d <= 3 else -1,
        )
        inputs.append(pair^)
    var turns = max(2, min(4096, 1048576 // n // len(inputs[0][1])))
    comptime for band in [False, True]:
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for i in range(turns):
                ref data = inputs[i % 2]
                var a = black_box(data[0][:])
                var b = black_box(data[1][:])
                comptime if band:
                    check += levenshtein_within(a, b, 3).or_else(-1)
                else:
                    var answer = levenshtein_distance(a, b)
                    check += answer if answer <= 3 else -1
            report(
                label,
                n,
                "band" if band else "full",
                sample,
                turns,
                perf_counter_ns() - start,
                check,
            )


def _script(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[Tuple[List[Int], List[Int]]]()
    for v in range(2):
        var pair = _strings(n, mode, v)
        var d = _edit_check(pair[0], pair[1])
        var steps = edit_script(pair[0], pair[1])
        var a = 0
        var b = 0
        var cost = 0
        for step in steps:
            assert_equal(step.source, a)
            assert_equal(step.target, b)
            if step.kind == EditKind.keep:
                assert_equal(pair[0][a], pair[1][b])
            else:
                cost += 1
            if step.kind != EditKind.insert:
                a += 1
            if step.kind != EditKind.remove:
                b += 1
        assert_equal(a, len(pair[0]))
        assert_equal(b, len(pair[1]))
        assert_equal(cost, d)
        inputs.append(pair^)
    var turns = max(2, min(4096, 262144 // n // len(inputs[0][1])))
    comptime for script in [False, True]:
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for i in range(turns):
                ref data = inputs[i % 2]
                var first = black_box(data[0][:])
                var second = black_box(data[1][:])
                comptime if script:
                    var result = edit_script(first, second)
                    keep(result)
                    for step in result:
                        if step.kind != EditKind.keep:
                            check += 1
                else:
                    check += levenshtein_distance(first, second)
            report(
                label,
                n,
                "script" if script else "distance",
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
    for n in [7, 32, 129, 1025]:
        _common(n, 0, "lcs-random")
        _common(n, 1, "lcs-near")
        _common(n, 2, "lcs-skew")
        _common(n, 3, "lcs-disjoint")
    for n in [7, 32, 129, 1025]:
        _distance(n, 0, "edit-random")
        _distance(n, 1, "edit-near")
        _distance(n, 2, "edit-skew")
        _distance(n, 3, "edit-disjoint")
    for n in [7, 32, 129, 1025]:
        _script(n, 0, "script-random")
        _script(n, 1, "script-near")
        _script(n, 2, "script-skew")
        _script(n, 3, "script-disjoint")
