"""Exhaustive sequence witnesses and independent dynamic programs."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.collections import ImmSpan
from std.memory import ArcPointer
from std.sys import size_of
from datastructures.sequences import _script_capacity
from datastructures import (
    edit_script,
    EditKind,
    EditStep,
    levenshtein_distance,
    levenshtein_within,
    SequenceError,
    longest_common_subsequence,
    common_subsequence_length,
    lcs_length,
    longest_increasing_subsequence,
    increasing_subsequence_length,
)


def _digits(n: Int, var code: Int, base: Int) -> List[Int]:
    var out_data = List[Int]()
    for _ in range(n):
        out_data.append(code % base)
        code //= base
    return out_data^


def _brute(a: ImmSpan[Int, _], allow_ties: Bool) -> Int:
    var best = 0
    for mask in range(1 << len(a)):
        var prev = 0
        var size = 0
        for i in range(len(a)):
            if (mask >> i) & 1:
                if size and (a[i] < prev or (not allow_ties and a[i] == prev)):
                    size = 0
                    break
                prev = a[i]
                size += 1
        best = max(best, size)
    return best


def test_increasing_subsets() raises:
    var count = 1
    for n in range(9):
        for code in range(count):
            var a = _digits(n, code, 3)
            var before = a.copy()
            comptime for ties in [False, True]:
                var expected = _brute(a, ties)
                var indices = longest_increasing_subsequence[ties](a)
                assert_equal(len(indices), expected)
                assert_equal(increasing_subsequence_length[ties](a), expected)
                var selected = List[Int]()
                var previous = -1
                for i in indices:
                    assert_true(previous < i and i < n)
                    if previous >= 0 and not ties:
                        assert_true(a[previous] < a[i])
                    selected.append(a[i])
                    previous = i
                var ordered = selected.copy()
                sort(ordered)
                assert_equal(ordered, selected)
            assert_equal(a, before)
        count *= 3


@fieldwise_init
struct _Entry(Movable):
    var rank: Int
    var description: String


def test_increasing_order_and_complexity() raises:
    var entries = List[_Entry]()
    for key in [3, 3, 1, 2, 2, 0]:
        entries.append(_Entry(key, String("row")))

    def descending(x: _Entry, y: _Entry) -> Bool:
        return x.rank > y.rank

    var strict: List[Int] = [1, 4, 5]
    var weak: List[Int] = [0, 1, 3, 4, 5]
    assert_equal(longest_increasing_subsequence(entries, descending), strict)
    assert_equal(
        longest_increasing_subsequence[True](entries, descending), weak
    )
    assert_equal(
        increasing_subsequence_length[True](entries, descending), len(weak)
    )
    var calls = 0

    def counted(x: Int, y: Int) {mut calls} -> Bool:
        calls += 1
        return x < y

    var data = List[Int]()
    for i in range(4096):
        data.append(i)
    assert_equal(increasing_subsequence_length(data, counted), 4096)
    assert_true(calls <= 12 * 4096)
    var flat = List[Int](length=4096, fill=7)
    assert_equal(longest_increasing_subsequence(flat)[0], 4095)
    assert_equal(increasing_subsequence_length[True](flat), 4096)
    var words: List[String] = ["c", "a", "ant", "b"]
    assert_equal(increasing_subsequence_length(words), 3)


def _table_length(a: ImmSpan[Int, _], b: ImmSpan[Int, _]) -> Int:
    var stride = len(b) + 1
    var cells = List[Int](length=(len(a) + 1) * stride, fill=0)
    for i in range(len(a)):
        for j in range(len(b)):
            var at = (i + 1) * stride + j + 1
            var best = max(cells[at - 1], cells[at - stride])
            if a[i] == b[j]:
                best = max(best, 1 + cells[at - stride - 1])
            cells[at] = best
    return cells[len(cells) - 1]


def _verify_common(
    a: ImmSpan[Int, _], b: ImmSpan[Int, _], expected: Int
) raises:
    var pairs = longest_common_subsequence(a, b)
    assert_equal(len(pairs), expected)
    assert_equal(common_subsequence_length(a, b), expected)
    assert_equal(lcs_length(a, b), expected)
    var left = -1
    var right = -1
    for i in range(len(pairs)):
        var u = pairs[i][0]
        var v = pairs[i][1]
        assert_true(left < u and u < len(a))
        assert_true(right < v and v < len(b))
        assert_equal(a[u], b[v])
        left = u
        right = v


def test_common_exhaustive() raises:
    for m in range(7):
        for x in range(1 << m):
            var a = _digits(m, x, 2)
            for n in range(7):
                for y in range(1 << n):
                    var b = _digits(n, y, 2)
                    _verify_common(a, b, _table_length(a, b))


def test_common_skew_and_ties() raises:
    var a = List[Int](length=65539, fill=9)
    var b: List[Int] = [2, 3]
    _verify_common(a, b, 0)
    a[0] = 2
    a[len(a) - 1] = 3
    _verify_common(a, b, 2)
    _verify_common(b, a, 2)
    _verify_common(a, a[:3], 3)
    var left: List[String] = ["a", "b"]
    var right: List[String] = ["b", "a"]
    var pairs = longest_common_subsequence(left, right)
    assert_equal(len(pairs), 1)
    assert_equal(pairs[0][0], 1)
    assert_equal(pairs[0][1], 0)
    var word: List[String] = ["a", "a", "a", "b"]
    var singleton = longest_common_subsequence(left[:1], word)
    assert_equal(singleton[0][1], 0)


def _edit_table(a: ImmSpan[Int, _], b: ImmSpan[Int, _]) -> Int:
    # Shortest paths from the upper left in the full edit graph.
    var stride = len(b) + 1
    var cells = List[Int](
        length=(len(a) + 1) * stride, fill=len(a) + len(b) + 1
    )
    cells[0] = 0
    for i in range(len(a) + 1):
        for j in range(len(b) + 1):
            var p = i * stride + j
            if i < len(a):
                cells[p + stride] = min(cells[p + stride], cells[p] + 1)
            if j < len(b):
                cells[p + 1] = min(cells[p + 1], cells[p] + 1)
            if i < len(a) and j < len(b):
                var cost = 0 if a[i] == b[j] else 1
                cells[p + stride + 1] = min(
                    cells[p + stride + 1], cells[p] + cost
                )
    return cells[len(cells) - 1]


def test_distance_exhaustive() raises:
    for m in range(7):
        for x in range(1 << m):
            var a = _digits(m, x, 2)
            for n in range(7):
                for y in range(1 << n):
                    var b = _digits(n, y, 2)
                    var d = _edit_table(a, b)
                    assert_equal(levenshtein_distance(a, b), d)
                    for k in range(8):
                        var result = levenshtein_within(a, b, k)
                        assert_equal(result.or_else(-1), d if d <= k else -1)


def test_distance_boundaries() raises:
    var a = List[Int](length=65539, fill=7)
    var b = a.copy()
    assert_equal(levenshtein_within(a, b, 0).or_else(-1), 0)
    b[0] = 9
    b[len(b) - 1] = 9
    assert_true(not levenshtein_within(a, b, 1))
    assert_equal(levenshtein_within(a, b, 2).or_else(-1), 2)
    assert_true(not levenshtein_within(a, b[:12], 33))
    assert_equal(levenshtein_within(a, b[:1], Int.max).or_else(-1), len(a))
    assert_equal(levenshtein_within(a[:0], b, Int.max - 1).or_else(-1), len(b))
    with assert_raises(error=SequenceError.negative_cutoff):
        _ = levenshtein_within(a[:0], b[:0], Int.min)
    var kitten = String("kitten")
    var sitting = String("sitting")
    var first = StringSpan(kitten).as_bytes()
    var second = StringSpan(sitting).as_bytes()
    assert_equal(levenshtein_distance(first, second), 3)
    assert_true(not levenshtein_within(first, second, 2))
    assert_equal(levenshtein_within(first, second, 3).or_else(-1), 3)


def _replay(
    a: ImmSpan[Int, _], b: ImmSpan[Int, _], steps: List[EditStep]
) raises:
    var rebuilt = List[Int]()
    var moves = 0
    var i = 0
    var j = 0
    for step in steps:
        assert_equal(step.source, i)
        assert_equal(step.target, j)
        if step.kind != EditKind.insert:
            assert_true(i < len(a))
        if step.kind != EditKind.remove:
            assert_true(j < len(b))
        if step.kind == EditKind.keep:
            assert_equal(a[i], b[j])
            rebuilt.append(a[i])
        else:
            moves += 1
            if step.kind == EditKind.replace:
                assert_true(a[i] != b[j])
            if step.kind != EditKind.remove:
                rebuilt.append(b[j])
        if step.kind != EditKind.insert:
            i += 1
        if step.kind != EditKind.remove:
            j += 1
    assert_equal(i, len(a))
    assert_equal(j, len(b))
    assert_equal(len(rebuilt), len(b))
    for k in range(len(b)):
        assert_equal(rebuilt[k], b[k])
    assert_equal(moves, levenshtein_distance(a, b))
    assert_equal(moves, _edit_table(a, b))


def test_edit_script_exhaustive() raises:
    for m in range(7):
        for x in range(1 << m):
            var a = _digits(m, x, 2)
            for n in range(7):
                for y in range(1 << n):
                    var b = _digits(n, y, 2)
                    var steps = edit_script(a, b)
                    _replay(a, b, steps)


def test_edit_boundaries_and_ties() raises:
    comptime limit = Int.max // size_of[EditStep]()
    assert_equal(_script_capacity(limit - 1, 1), limit)
    with assert_raises(error=SequenceError.script_too_large):
        _ = _script_capacity(limit, 1)
    with assert_raises(error=SequenceError.script_too_large):
        _ = _script_capacity(1, Int.max)
    var a: List[Int] = [1, 2]
    var b: List[Int] = [2, 1]
    var swapped = edit_script(a, b)
    # Three cuts cost two. The smallest split is zero.
    assert_equal(len(swapped), 3)
    assert_equal(swapped[0].kind, EditKind.remove)
    assert_equal(swapped[1].kind, EditKind.keep)
    assert_equal(swapped[2].kind, EditKind.insert)
    assert_equal(swapped[2].source, 2)
    var longer: List[Int] = [0, 0, 1, 1, 7, 8]
    var steps = edit_script(a[:1], longer)
    _replay(a[:1], longer, steps)
    assert_equal(steps[2].kind, EditKind.keep)
    for k in range(len(steps)):
        assert_equal(steps[k].source, 0 if k <= 2 else 1)
    var w: List[String] = ["orange", "red", "blue"]
    var target: List[String] = ["blue", "blue"]
    var edits = edit_script(w, target)
    assert_equal(edits[len(edits) - 1].kind, EditKind.keep)
    assert_equal(len(edit_script(w[:0], w[:0])), 0)
    var huge = List[Int](length=65539, fill=3)
    var trailing = edit_script(a, huge)
    assert_equal(len(trailing), len(huge))
    assert_equal(trailing[0].source, 0)
    assert_equal(trailing[len(trailing) - 1].target, len(huge) - 1)


def _costs(
    a: ImmSpan[Int, _], b: ImmSpan[Int, _], replace: Bool
) -> List[List[Int]]:
    var table = List[List[Int]]()
    for i in range(len(a) + 1):
        var row = List[Int]()
        for j in range(len(b) + 1):
            var best = i + j
            if i and j:
                best = 1 + min(table[i - 1][j], row[j - 1])
                if a[i - 1] == b[j - 1]:
                    best = min(best, table[i - 1][j - 1])
                elif replace:
                    best = min(best, 1 + table[i - 1][j - 1])
            row.append(best)
        table.append(row^)
    return table^


def _split(a: List[Int], b: List[Int], replace: Bool) -> Int:
    # The documented rule: first best cut of b opposite the middle of a.
    var mid = len(a) // 2
    var before = _costs(a[:mid], b, replace)
    var c = a.copy()
    var d = b.copy()
    c.reverse()
    d.reverse()
    var after = _costs(ImmSpan(c)[: len(a) - mid], d, replace)
    var cut = 0
    for j in range(len(b) + 1):
        if (
            before[mid][j] + after[len(a) - mid][len(b) - j]
            < before[mid][cut] + after[len(a) - mid][len(b) - cut]
        ):
            cut = j
    return cut


def _model_pairs(
    a: List[Int], b: List[Int], x: Int, y: Int, mut out_pairs: List[Int]
):
    if len(a) > 1 and len(b) > 1:
        var mid = len(a) // 2
        var cut = _split(a, b, False)
        _model_pairs(List(a[:mid]), List(b[:cut]), x, y, out_pairs)
        _model_pairs(List(a[mid:]), List(b[cut:]), x + mid, y + cut, out_pairs)
        return
    for i in range(len(a)):
        for j in range(len(b)):
            if a[i] == b[j]:
                out_pairs.append(x + i)
                out_pairs.append(y + j)
                return


def _model_keeps(
    a: List[Int], b: List[Int], x: Int, y: Int, mut out_pairs: List[Int]
):
    # Keeps and replacements of the documented script.
    if len(a) > 1 and len(b) > 1:
        var mid = len(a) // 2
        var cut = _split(a, b, True)
        _model_keeps(List(a[:mid]), List(b[:cut]), x, y, out_pairs)
        _model_keeps(List(a[mid:]), List(b[cut:]), x + mid, y + cut, out_pairs)
        return
    if len(a) and len(b):
        var count = len(out_pairs)
        _model_pairs(a, b, x, y, out_pairs)
        if len(out_pairs) == count:
            out_pairs.append(x)
            out_pairs.append(y)


def test_witnesses_follow_the_documented_cuts() raises:
    var state = UInt64(66)
    for round in range(500):
        var letters = 1 + round % 4
        var a = List[Int]()
        var b = List[Int]()
        for _ in range(round % 41):
            state = state * 6364136223846793005 + 1442695040888963407
            a.append(Int((state >> 33) % UInt64(letters)))
            # Mostly similar inputs, so the bands stay narrow.
            var change = Int(state >> 45) % (2 if round % 5 == 0 else 14)
            if change != 0:
                b.append(a[len(a) - 1])
            if change == 1:
                b.append(Int((state >> 55) % UInt64(letters)))
        for turn in range(2):
            var longer = a.copy() if len(a) >= len(b) else b.copy()
            var shorter = b.copy() if len(a) >= len(b) else a.copy()
            var swapped = len(a) < len(b)
            var expected = List[Int]()
            _model_pairs(longer, shorter, 0, 0, expected)
            var pairs = List[Int]()
            for p in longest_common_subsequence(a, b):
                pairs.append(p[1] if swapped else p[0])
                pairs.append(p[0] if swapped else p[1])
            assert_equal(pairs, expected)
            expected.clear()
            _model_keeps(longer, shorter, 0, 0, expected)
            pairs.clear()
            var steps = edit_script(a, b)
            for step in steps:
                if step.kind in (EditKind.keep, EditKind.replace):
                    pairs.append(step.target if swapped else step.source)
                    pairs.append(step.source if swapped else step.target)
            assert_equal(pairs, expected)
            _replay(a, b, steps)
            assert_equal(common_subsequence_length(a, b), _table_length(a, b))
            var d = _edit_table(a, b)
            for k in [0, 1, d - 1, d, d + 1, len(a) // 4, len(a) // 4 + 1]:
                if k >= 0:
                    assert_equal(
                        levenshtein_within(a, b, k).or_else(-1),
                        d if d <= k else -1,
                    )
            if turn == 0:
                swap(a, b)


def test_frontier_and_table_on_longer_inputs() raises:
    # Around the switch from a frontier to a table, in both orders.
    var state = UInt64(7)
    for round in range(120):
        var a = List[Int]()
        var b = List[Int]()
        var rate = 1 + round % 24
        for _ in range(180 + round % 60):
            state = state * 6364136223846793005 + 1442695040888963407
            var x = Int((state >> 33) % 6)
            a.append(x)
            if (state >> 45) % 48 >= UInt64(rate):
                b.append(x)
            elif (state >> 57) & 1:
                b.append(9)
        var d = _edit_table(a, b)
        assert_equal(levenshtein_distance(a, b), d)
        assert_equal(levenshtein_distance(b, a), d)
        for k in [d - 1, d, d + 40]:
            var found = levenshtein_within(a, b, max(k, 0)).or_else(-1)
            assert_equal(found, d if d <= max(k, 0) else -1)
        var length = _table_length(a, b)
        _verify_common(a, b, length)
        _verify_common(b, a, length)
        _replay(a, b, edit_script(a, b))


@fieldwise_init
struct _Counted(Copyable, Equatable):
    var value: Int
    var calls: ArcPointer[Int]

    def __eq__(self, other: Self) -> Bool:
        self.calls[] += 1
        return self.value == other.value


def test_similar_inputs_need_few_comparisons() raises:
    var calls = ArcPointer(0)
    var a = List[_Counted]()
    for i in range(20000):
        a.append(_Counted(i % 17, calls.copy()))
    var b = a.copy()
    _ = b.pop(15000)
    b.insert(300, _Counted(40, calls.copy()))
    b[9000].value = 41
    assert_equal(levenshtein_distance(a, b), 3)
    assert_equal(common_subsequence_length(a, b), 19998)
    assert_equal(levenshtein_within(a, b, 5).or_else(-1), 3)
    assert_true(calls[] < 40 * len(a))
    assert_equal(len(longest_common_subsequence(b, a)), 19998)
    assert_equal(len(edit_script(a, b)), 20001)
    assert_true(calls[] < 120 * len(a))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
