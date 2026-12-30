"""Measure comparator plans, queries, grouping and stable sorting separately."""

from std.benchmark import keep
from std.collections import MutSpan
from std.time import perf_counter_ns
from datastructures import OrderedSplitters, SampleOrder, sample_sort_by
from value_timing import header, measure


@fieldwise_init
struct Tag(ImplicitlyCopyable):
    var key: Int
    var index: Int


struct Order[mode: Int](SampleOrder):
    comptime Key = Tag

    @staticmethod
    def less(a: Tag, b: Tag) -> Bool:
        comptime if Self.mode == 1:
            return a.key % 5 < b.key % 5
        else:
            return a.key > b.key


def _data(n: Int, skew: Bool) -> List[Tag]:
    var data = List[Tag](capacity=n)
    var s = UInt64(20261230)
    for i in range(n):
        s = s * 6364136223846793005 + 1442695040888963407
        var key = Int(s >> 33)
        if skew and i % 23:
            key = 0
        data.append(Tag(key, i))
    return data^


def _plans(n: Int) raises:
    comptime Plan = OrderedSplitters[Order[0]]
    var data = _data(n, False)
    var plan = Plan(data, 8)

    def construct() raises {data} -> UInt64:
        var sample = Plan(data, 8)
        var check = UInt64(0)
        for cut in sample.cuts():
            check = check * 65599 + UInt64(cut.index)
        return check

    def count() {plan, data} -> UInt64:
        var check = UInt64(0)
        for size in plan.counts(data):
            check = check * 65599 + UInt64(size)
        return check

    var reps = max(1, 8192 // n)
    for sample in range(-2, 7):
        measure(3, n, 1, sample, construct, repetitions=64)
        measure(4, n, 1, sample, count, repetitions=reps)


def _trial[mode: Int](n: Int, workers: Int) raises:
    var data = _data(n, mode == 2)
    var expected = data.copy()
    var plan = OrderedSplitters[Order[0]](data, 8)
    comptime if mode == 5:

        def before(a: Tag, b: Tag) {plan} -> Bool:
            return plan.bucket(a) < plan.bucket(b)

        sort[stable=True](expected, before)
    else:
        sort[stable=True](expected, Order[mode].less)

    var reps = max(1, 8192 // n)
    var batch = List[Tag](capacity=n * reps)
    for sample in range(-2, 7):
        batch.clear()
        for _ in range(reps):
            batch.extend(Span(data))
        var start = perf_counter_ns()
        for j in range(reps):
            var part = MutSpan(batch)[j * n : (j + 1) * n]
            comptime if mode == 5:
                var boundaries = plan.scatter(part)
                keep(boundaries)
            else:
                if workers == 0:
                    sort[stable=True](part, Order[mode].less)
                else:
                    sample_sort_by[Order[mode]](part, workers=workers)
            keep(part)
        var elapsed = perf_counter_ns() - start
        var check = UInt64(0)
        for i in range(len(batch)):
            ref want = expected[i % n]
            if batch[i].key != want.key or batch[i].index != want.index:
                raise Error("unstable result")
            check = check * 65599 + UInt64(batch[i].index)
        keep(check)
        if sample >= 0:
            print(
                mode,
                n,
                workers,
                sample,
                reps,
                Float64(elapsed) / Float64(reps),
                check,
                sep=",",
            )


def main() raises:
    header()
    for n in [17, 4099, 65539, 262147]:
        _plans(n)
        _trial[5](n, 1)
        comptime for mode in range(3):
            for workers in [0, 1, 2, 4]:
                _trial[mode](n, workers)
