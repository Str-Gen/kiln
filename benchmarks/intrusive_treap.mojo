"""Time binding, insertion, equivalent ranges, unlink and rank selection."""

from std.benchmark import keep
from std.testing import assert_equal
from std.time import perf_counter_ns

from datastructures import TreapNode, IntrusiveTreap
from value_timing import header


def _case(n: Int, pattern: Int) raises:
    var distinct = n // 8 if pattern == 2 else n
    var rows = List[TreapNode[Int, Int, Int]](capacity=n)
    var order = List[Int](capacity=n)
    var priority = UInt32(13579)
    for i in range(n):
        priority = priority * 1664525 + 1013904223
        rows.append(TreapNode(i % distinct, Int(priority), i))
        order.append(i)
    if pattern != 0:
        var state = UInt32(20261230)
        for i in range(n - 1, 0, -1):
            state = state * 1664525 + 1013904223
            var j = Int(state) % (i + 1)
            var tmp = order[i]
            order[i] = order[j]
            order[j] = tmp
    var reps = max(2, 4096 // n)
    for sample in range(-2, 7):
        var times = [0, 0, 0, 0, 0]
        var sums = [UInt64(0), UInt64(0), UInt64(0), UInt64(0), UInt64(0)]
        for _ in range(reps):
            var start = perf_counter_ns()
            var index = IntrusiveTreap(Span(rows))
            keep(index)
            var bound = perf_counter_ns()
            for slot in order:
                index.insert(slot)
            keep(index)
            var inserted = perf_counter_ns()
            var total = UInt64(0)
            for key in range(-1, distinct + 1):
                for i in index.equal_range(key):
                    total = total * 257 + UInt64(index.value(i))
            keep(total)
            var queried = perf_counter_ns()
            var positions = UInt64(0)
            for i in order:
                positions = positions * 257 + UInt64(index.rank(i))
                positions = positions * 257 + UInt64(index.nth(i).value())
            keep(positions)
            var ranked = perf_counter_ns()
            var successors = UInt64(0)
            for i in range(n):
                var following = index.unlink(i)
                var code = following.value() + 1 if following else 0
                successors = successors * 257 + UInt64(code)
            keep(successors)
            var erased = perf_counter_ns()
            assert_equal(len(index), 0)
            _ = index^
            times[0] += bound - start
            times[1] += inserted - bound
            times[2] += queried - inserted
            times[3] += erased - ranked
            times[4] += ranked - queried
            sums[0] += UInt64(n)
            sums[1] += total
            sums[2] += total
            sums[3] += successors
            sums[4] += positions
        if sample >= 0:
            for stage in range(5):
                print(
                    10 * pattern + stage,
                    n,
                    1,
                    sample,
                    reps,
                    Float64(times[stage]) / Float64(reps),
                    sums[stage],
                    sep=",",
                )


def main() raises:
    header()
    for n in [16, 256, 4096, 65536]:
        for pattern in range(3):
            _case(n, pattern)
