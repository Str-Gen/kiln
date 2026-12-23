"""Bounded runs and streaming operators on checked, in-memory sources."""

from std.benchmark import keep
from std.testing import assert_equal, assert_true
from std.time import perf_counter_ns
from datastructures import (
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


def main() raises:
    header()
    for n in [31, 1025, 16385]:
        _external(n, 2, "slots2")
        _external(n, 8, "slots8")
        _external(n, 64, "slots64")
