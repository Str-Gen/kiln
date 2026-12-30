"""Time unique-owner creation, lookup, merge and extraction separately."""

from std.benchmark import keep
from std.memory import OwnedPointer
from std.testing import assert_equal
from std.time import perf_counter_ns
from datastructures import PointerHashMap
from value_timing import header


def _hash[group: Int](i: Int) -> UInt64:
    return UInt64(i // group) * 11400714819323198485


def _case[group: Int, w: Int](n: Int) raises:
    comptime Index = PointerHashMap[Int, Int, _hash[group], w]
    var reps = max(2, 4096 // n)
    for sample in range(-2, 7):
        var times = [0, 0, 0, 0]
        var sums = [UInt64(0), UInt64(0), UInt64(0), UInt64(0)]
        for _ in range(reps):
            var start = perf_counter_ns()
            var source = Index()
            var dest = Index()
            for i in range(n):
                _ = source.insert(i, OwnedPointer(i))
                if i % 3 == 0:
                    _ = dest.insert(i, OwnedPointer(i + n))
            keep(source)
            keep(dest)
            var built = perf_counter_ns()
            var total = UInt64(0)
            for i in range(n):
                var key = (17 * i) % n
                total = total * 257 + UInt64(source[key])
                total = total * 257 + UInt64((key + n) in source)
            keep(total)
            var queried = perf_counter_ns()
            var moved = dest.merge(source)
            keep(moved)
            var merged = perf_counter_ns()
            var values = UInt64(0)
            for i in range(n):
                var owner = dest.extract(i)
                values = values * 257 + UInt64(owner.value()[])
            keep(values)
            var extracted = perf_counter_ns()
            assert_equal(len(dest), 0)
            assert_equal(len(source), (n + 2) // 3)
            assert_equal(moved, n - len(source))
            times[0] += built - start
            times[1] += queried - built
            times[2] += merged - queried
            times[3] += extracted - merged
            sums[0] += total
            sums[1] += total
            sums[2] += UInt64(moved) + values
            sums[3] += values
        if sample >= 0:
            for stage in range(4):
                print(
                    10 * Int(group == 8) + stage,
                    n,
                    w,
                    sample,
                    reps,
                    Float64(times[stage]) / Float64(reps),
                    sums[stage],
                    sep=",",
                )


def main() raises:
    header()
    for n in [7, 65, 4099, 65539]:
        comptime for group in [1, 8]:
            comptime for w in [1, 16, 64]:
                _case[group, w](n)
