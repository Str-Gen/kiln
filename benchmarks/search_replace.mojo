"""Prefix and sequence search workloads. See docs/search-replace.md."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep, black_box
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import (
    TextEdit,
    apply_text_edits,
    WildcardPattern,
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


def _wild_time(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[String]()
    var patterns = List[String]()
    var compiled = List[WildcardPattern]()
    for v in range(2):
        var pattern = String()
        var text = String()
        if mode == 0:
            pattern.write("*\\?")
            for _ in range(n - 1):
                text.write("β")
            text.write("?" if v == 0 else "!")
        elif mode == 1:
            for _ in range(32):
                pattern.write("*a")
            pattern.write("*Z")
            for _ in range(n - 1):
                text.write("a")
            text.write("Z" if v == 0 else "z")
        else:
            for _ in range(129 + v):
                pattern.write("*")
            for _ in range(n):
                text.write("a" if v == 0 else "b")
        var p = WildcardPattern(pattern)
        var expected = mode == 2 or (v == 0 and (mode == 0 or n >= 33))
        assert_equal(p.matches(text), expected)
        assert_equal(
            p.token_count(), 2 if mode == 0 else 66 if mode == 1 else 1
        )
        patterns.append(pattern^)
        inputs.append(text^)
        compiled.append(p^)
    var turns = max(2, min(4096, 65536 // n))
    comptime for reuse in [False, True]:
        comptime name = "reuse" if reuse else "scalar"
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for i in range(turns):
                var text = black_box(StringSpan(inputs[i % 2]))
                comptime if reuse:
                    check += Int(compiled[i % 2].matches(text))
                else:
                    var mask = WildcardPattern(
                        black_box(StringSpan(patterns[i % 2]))
                    )
                    check += Int(mask.matches(text))
            report(
                label, n, name, sample, turns, perf_counter_ns() - start, check
            )


def _backwards(source: String, edits: ImmSpan[TextEdit, _]) -> String:
    var current = source.copy()
    for i in range(len(edits) - 1, -1, -1):
        ref edit = edits[i]
        var changed = String()
        changed.write(StringSpan(current)[byte = : edit.start])
        changed.write(edit.replacement)
        changed.write(StringSpan(current)[byte = edit.stop :])
        current = changed^
    return current^


def _editing(n: Int, mode: Int, label: StringSpan) raises:
    var sources = List[String]()
    var operations = List[List[TextEdit]]()
    for v in range(2):
        var source = String()
        for i in range(n):
            source.write(chr(97 + (i + v) % 26))
        var edits = List[TextEdit]()
        for i in range(0, n, 8):
            if mode == 0:
                edits.append(TextEdit(i, min(n, i + 3), "é"))
            elif mode == 1:
                edits.append(TextEdit(i, i, "a"))
                edits.append(TextEdit(i, i, "β"))
            else:
                edits.append(TextEdit(i, min(n, i + 6), ""))
        var expected = _backwards(source, edits)
        var got = source.copy()
        apply_text_edits(got, edits)
        assert_equal(got, expected)
        sources.append(source^)
        operations.append(edits^)
    var turns = max(2, min(4096, 65536 // n, 1048576 // (n * n)))
    comptime for slow in [False, True]:
        comptime name = "reverse" if slow else "scalar"
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for j in range(turns):
                ref source = sources[j % 2]
                ref edits = operations[j % 2]
                keep(source)
                keep(edits)
                var result: String
                comptime if slow:
                    result = _backwards(source, edits)
                else:
                    result = source.copy()
                    apply_text_edits(result, edits)
                keep(result)
                check += result.byte_length()
                if result.byte_length():
                    check += Int(StringSpan(result).as_bytes()[0])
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

    for n in [1, 17, 257, 4097, 65539]:
        _wild_time(n, 0, "wild-escape")
        _wild_time(n, 1, "wild-nested")
        _wild_time(n, 2, "wild-stars")

    for n in [1, 17, 257, 1025, 4097]:
        _editing(n, 0, "edits-replace")
        _editing(n, 1, "edits-insert")
        _editing(n, 2, "edits-delete")
