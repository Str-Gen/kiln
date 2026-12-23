"""Compare building, counting, reading and removing equivalent-key groups."""

from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import HashMultiMap


def _digest(k: UInt64) -> UInt64:
    var x = (k + 20261223) * 11400714819323198485
    return x ^ (x >> 29)


def _report[
    width: Int
](
    groups: Int,
    repeats: Int,
    op: StringSpan,
    sample: Int,
    start: Int,
    count: Int,
    checksum: UInt64,
):
    keep(checksum)
    var elapsed = perf_counter_ns() - start
    if sample >= 0:
        print(
            groups,
            repeats,
            op,
            width,
            sample,
            Float64(elapsed) / Float64(count),
            checksum,
            sep=",",
        )


def _sample[
    width: Int
](groups: Int, repeats: Int, sample: Int, queries: ImmSpan[UInt64, _]) raises:
    var n = groups * repeats
    var start = perf_counter_ns()
    var m = HashMultiMap[UInt64, UInt64, _digest, width]()
    for i in range(n):
        m.insert(UInt64(i * 2017 & (groups - 1)), UInt64(i + 1))
    keep(m)
    _report[width](groups, repeats, "build", sample, start, n, UInt64(len(m)))

    var total = UInt64(0)
    start = perf_counter_ns()
    for k in queries:
        total += UInt64(m.count(k))
    _report[width](groups, repeats, "count", sample, start, len(queries), total)

    total = 0
    start = perf_counter_ns()
    for k in queries:
        for value in m.values(k):
            total += value
    _report[width](groups, repeats, "read", sample, start, len(queries), total)

    total = 0
    start = perf_counter_ns()
    for i in range(groups):
        total += UInt64(m.erase_all(UInt64(i)))
    _report[width](groups, repeats, "erase", sample, start, groups, total)
    if len(m) != 0:
        raise Error("groups remain after erasure")


def main() raises:
    print("groups,repeats,op,width,sample,ns,checksum")
    for groups in [512, 32768]:
        var queries = List[UInt64](capacity=32768)
        var state = black_box(UInt64(20261223))
        for _ in range(32768):
            state = state * 6364136223846793005 + 1442695040888963407
            queries.append((state >> 32) & UInt64(2 * groups - 1))
        for repeats in [1, 4, 16]:
            for sample in range(-2, 7):
                comptime for width in [1, 8, 16, 32]:
                    _sample[width](groups, repeats, sample, queries)
