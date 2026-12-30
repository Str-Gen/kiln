"""Time unique chaining at two loads and with adversarial full-hash collisions."""

from std.benchmark import keep
from std.testing import assert_equal
from std.time import perf_counter_ns

from datastructures import HashNode, IntrusiveHash
from value_timing import header


def _mix(i: Int) -> UInt64:
    return UInt64(i) * 11400714819323198485


def _same(i: Int) -> UInt64:
    return UInt64.max


def _case[digest: def(Int) thin -> UInt64](n: Int, pattern: Int) raises:
    var rows = List[HashNode[Int, Int]](capacity=n)
    var model = Dict[Int, Int]()
    for i in range(n):
        var key = (i * 331) % n
        rows.append(HashNode(key, i))
        model[key] = i
    var initial = n // 8 if pattern == 1 else n
    var reps = max(2, 2048 // n)
    for sample in range(-2, 7):
        var times = [0, 0, 0, 0]
        var sums = [UInt64(0), UInt64(0), UInt64(0), UInt64(0)]
        var standard_ns = 0
        for _ in range(reps):
            var table = IntrusiveHash[
                Int, Int, 1, origin_of(rows[0]), digest, grow=False
            ](Span(rows), buckets=initial)
            var start = perf_counter_ns()
            var linked = 0
            for i in range(n):
                linked += Int(table.insert(i))
            keep(table)
            var inserted = perf_counter_ns()
            var code = UInt64(0)
            for k in range(2 * n):
                var slot = table.find(k)
                code = code * 257 + UInt64(slot.value() + 1 if slot else 0)
            keep(code)
            var searched = perf_counter_ns()
            table.rehash(2 * n + 1)
            keep(table)
            var resized = perf_counter_ns()
            for i in range(n):
                table.unlink(i)
            keep(table)
            var erased = perf_counter_ns()
            var expected = UInt64(0)
            for k in range(2 * n):
                var value = model.get(k)
                expected = expected * 257 + UInt64(
                    value.value() + 1 if value else 0
                )
            keep(expected)
            var checked = perf_counter_ns()
            assert_equal(linked, n)
            assert_equal(code, expected)
            assert_equal(table.size(), 0)
            assert_equal(table.bucket_count(), 2 * n + 1)
            times[0] += inserted - start
            times[1] += searched - inserted
            times[2] += resized - searched
            times[3] += erased - resized
            sums[0] += UInt64(linked)
            sums[1] += code
            sums[2] += UInt64(table.bucket_count())
            sums[3] += UInt64(linked - table.size())
            standard_ns += checked - erased
        if sample >= 0:
            for stage in range(4):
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
            print(
                10 * pattern + 1,
                n,
                -1,
                sample,
                reps,
                Float64(standard_ns) / Float64(reps),
                sums[1],
                sep=",",
            )


def main() raises:
    header()
    for n in [16, 256, 1024, 4096, 65536]:
        _case[_mix](n, 0)
        _case[_mix](n, 1)
        if n <= 1024:
            _case[_same](n, 2)
