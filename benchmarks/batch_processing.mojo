"""Bounded runs and streaming operators on checked, in-memory sources."""

from std.benchmark import keep
from std.testing import assert_equal, assert_true
from std.time import perf_counter_ns
from datastructures import (
    RecordDiffer,
    ChangeKind,
    GroupedReduction,
    IntSum,
    MergeJoin,
    MapEntry,
    ExternalRuns,
    external_sort_slot_bytes,
    external_stable_sort,
)
from timing import header, report


struct _IntRuns(ExternalRuns, Movable):
    comptime Record = Int
    var banks: List[List[List[Int]]]

    def __init__(out self, n: Int, width: Int):
        self.banks = List[List[List[Int]]]()
        for _ in range(3):
            self.banks.append(List[List[Int]]())
        for first in range(0, n, width):
            var run = List[Int]()
            for i in range(first, min(n, first + width)):
                run.append(i)
            self.banks[0].append(run^)

    def run_count(self, bank: Int) raises -> Int:
        return len(self.banks[bank])

    def run_length(self, bank: Int, run: Int) raises -> Int:
        return len(self.banks[bank][run])

    def read(mut self, bank: Int, run: Int, offset: Int) raises -> Int:
        return self.banks[bank][run][offset]

    def start_pass(mut self, bank: Int) raises:
        self.banks[bank].clear()

    def begin_run(mut self, bank: Int) raises:
        self.banks[bank].append(List[Int]())

    def write(mut self, bank: Int, item: Int) raises:
        var last = len(self.banks[bank]) - 1
        self.banks[bank][last].append(item)


def _measure(
    label: StringSpan,
    n: Int,
    variant: StringSpan,
    turns: Int,
    compute: Some[def(Int) raises -> Int],
) raises:
    for sample in range(-2, 7):
        var check = 0
        var start = perf_counter_ns()
        for i in range(turns):
            check += compute(i % 2)
        report(
            label, n, variant, sample, turns, perf_counter_ns() - start, check
        )


def _key(i: Int, v: Int) -> Int:
    return (i * 37 + i // 11 + 3 * v) % 19


def _external(n: Int, width: Int, variant: StringSpan) raises:
    var store = _IntRuns(n, width)
    var budget = width * external_sort_slot_bytes[Int]()
    for v in range(2):
        var expected = List[Int]()
        for run in store.banks[0]:
            expected.extend(Span(run))

        def by_key(a: Int, b: Int) {v} -> Bool:
            return _key(a, v) < _key(b, v)

        sort[stable=True](expected, by_key)
        var info = external_stable_sort(store, budget, by_key)
        assert_equal(store.banks[info.output_bank][0], expected)
        assert_equal(info.peak_buffered_records, min(n, width))
        assert_true(info.buffer_bytes <= budget)

    def compute(v: Int) raises {mut store, budget} -> Int:
        def before(a: Int, b: Int) {v} -> Bool:
            return _key(a, v) < _key(b, v)

        var info = external_stable_sort(store, budget, before)
        ref output = store.banks[info.output_bank][0]
        keep(output)
        return len(output) + output[0] + output[len(output) - 1]

    _measure("external-sort", n, variant, max(2, min(512, 16384 // n)), compute)


comptime _Row = MapEntry[Int, Int]


def _join_visit[
    check: Bool
](
    v: Int,
    left: List[_Row],
    right: List[_Row],
    n: Int,
    wanted: List[Int],
    width: Int,
    gap: Int,
) raises -> Int:
    var a = 0
    var b = 0
    var score = 0
    var seen = List[Int]()

    def first() raises {mut a, left, n, v} -> Optional[_Row]:
        if a == n:
            return None
        a += 1
        return _Row(left[a - 1].key, left[a - 1].value + v)

    def second() raises {mut b, right, n} -> Optional[_Row]:
        if b == n:
            return None
        b += 1
        return right[b - 1].copy()

    def send(key: Int, x: Int, y: Int) {mut score, mut seen, v} -> Bool:
        comptime if check:
            seen.append(key)
            seen.append(x - v)
            seen.append(y)
        score += key + x * 5 + y
        return True

    var join = MergeJoin[Int, Int, Int]()
    var done = join.pump(first, second, send)
    comptime if check:
        assert_true(done)
        assert_equal(seen, wanted)
        assert_equal(join.peak_right(), 0 if gap else min(n, width))
    keep(score)
    return score


def _join_work(n: Int, width: Int, gap: Int, variant: StringSpan) raises:
    var left = List[_Row](capacity=n)
    var right = List[_Row](capacity=n)
    for i in range(n):
        left.append(_Row(2 * (i // width), i))
        right.append(_Row(2 * (i // width) + gap, i))
    var wanted = List[Int]()
    for x in left:
        for y in right:
            if x.key == y.key:
                wanted.append(x.key)
                wanted.append(x.value)
                wanted.append(y.value)

    def compute(v: Int) raises {left, right, n, wanted, width, gap} -> Int:
        return _join_visit[False](v, left, right, n, wanted, width, gap)

    for v in range(2):
        assert_equal(
            _join_visit[True](v, left, right, n, wanted, width, gap), compute(v)
        )
    _measure("merge-join", n, variant, max(2, min(4096, 32768 // n)), compute)


def _reduce_rows[
    check: Bool
](data: List[_Row], expected: Dict[Int, Int], batch: Int) raises -> Int:
    var state = GroupedReduction[Int, IntSum]()
    var count = 0
    var score = 0
    for start in range(0, len(data), batch):
        var found = state.feed(data[start : min(len(data), start + batch)])
        keep(found)
        for row in found:
            comptime if check:
                assert_equal(row.key, count)
                assert_equal(row.value, expected[row.key])
                count += 1
            score += 3 * row.key + row.value
    var last = state.finish()
    if last:
        ref row = last.value()
        comptime if check:
            assert_equal(row.key, count)
            assert_equal(row.value, expected[row.key])
            count += 1
        score += 3 * row.key + row.value
    comptime if check:
        assert_equal(count, len(expected))
    return score


def _reductions(n: Int, width: Int, label: StringSpan) raises:
    var inputs = List[List[_Row]]()
    var sums = List[Dict[Int, Int]]()
    for v in range(2):
        var fixture = List[_Row]()
        var expected = Dict[Int, Int]()
        for i in range(n):
            var key = i // width
            var value = _key(i, v) - 9
            expected[key] = expected.get(key, 0) + value
            fixture.append(_Row(key, value))
        inputs.append(fixture^)
        sums.append(expected^)
    for batch in [1, 64, n]:

        def compute(v: Int) raises {inputs, sums, batch} -> Int:
            return _reduce_rows[False](inputs[v], sums[v], batch)

        for v in range(2):
            assert_equal(
                compute(v), _reduce_rows[True](inputs[v], sums[v], batch)
            )
        var turns = max(2, min(4096, 65536 // n))
        if batch == 1:
            _measure(label, n, "one", turns, compute)
        elif batch == 64:
            _measure(label, n, "64", turns, compute)
        else:
            _measure(label, n, "whole", turns, compute)


def _changes[
    check: Bool
](left: List[_Row], right: List[_Row], limit: Int) raises -> Int:
    var actual = Dict[Int, Int]()
    var target = Dict[Int, Int]()
    comptime if check:
        for x in left:
            actual[x.key] = x.value
        for y in right:
            target[y.key] = y.value
    var i = 0
    var j = 0

    def before() raises {mut i, left} -> Optional[_Row]:
        if i == len(left):
            return None
        i += 1
        return left[i - 1].copy()

    def after() raises {mut j, right} -> Optional[_Row]:
        if j == len(right):
            return None
        j += 1
        return right[j - 1].copy()

    var state = RecordDiffer[Int, Int]()
    var previous = Int.min
    var score = 0
    while not state.done():
        var events = state.read(before, after, limit)
        keep(events)
        for e in events:
            comptime if check:
                assert_true(e.key > previous)
                previous = e.key
                assert_equal(Bool(e.before), e.key in actual)
                assert_equal(Bool(e.after), e.key in target)
                if e.before:
                    assert_equal(e.before.value(), actual[e.key])
                if e.after:
                    assert_equal(e.after.value(), target[e.key])
                    if e.before:
                        assert_true(e.before.value() != e.after.value())
                    actual[e.key] = e.after.value()
                else:
                    _ = actual.pop(e.key)
            score += e.key
            if e.kind() != ChangeKind.insert:
                score += e.before.value()
            if e.kind() != ChangeKind.remove:
                score += 3 * e.after.value()
    comptime if check:
        assert_equal(len(actual), len(target))
        for key in target:
            assert_equal(actual[key], target[key])
    return score + i + j


def _diff_work(n: Int, shape: Int, label: StringSpan) raises:
    var inputs = List[List[_Row]]()
    var targets = List[List[_Row]]()
    for v in range(2):
        var left = List[_Row]()
        var right = List[_Row]()
        for i in range(n):
            var x = _key(i, v) - 9
            if shape != 0 or i % 2 == 0:
                left.append(_Row(i, x))
            if shape != 0 or i % 2 != 0:
                right.append(_Row(i, x + Int(shape == 2)))
        inputs.append(left^)
        targets.append(right^)
    for count in [1, 64, n]:

        def compute(v: Int) raises {inputs, targets, count} -> Int:
            return _changes[False](inputs[v], targets[v], count)

        for v in range(2):
            assert_equal(
                compute(v), _changes[True](inputs[v], targets[v], count)
            )
        var turns = max(2, min(4096, 65536 // n))
        if count == 1:
            _measure(label, n, "one", turns, compute)
        elif count == 64:
            _measure(label, n, "64", turns, compute)
        else:
            _measure(label, n, "whole", turns, compute)


def main() raises:
    header()
    for n in [31, 1025, 16385]:
        _external(n, 2, "slots2")
        _external(n, 8, "slots8")
        _external(n, 64, "slots64")
    for n in [31, 257, 4097]:
        _join_work(n, 1, 1, "disjoint")
        _join_work(n, 1, 0, "unique")
        _join_work(n, 16, 0, "duplicates")
    for n in [31, 4097, 65539]:
        _reductions(n, 1, "reduce-unique")
        _reductions(n, 17, "reduce-groups")
        _reductions(n, 65539, "reduce-single")
    for n in [31, 4097, 65539]:
        _diff_work(n, 0, "diff-disjoint")
        _diff_work(n, 1, "diff-unchanged")
        _diff_work(n, 2, "diff-updated")
