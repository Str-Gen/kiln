"""Shared default-hash workloads for Kiln and Mojo Dict and Set."""

from std.benchmark import black_box, keep
from std.collections import Set
from std.time import perf_counter_ns
from datastructures import HashMap, HashMultiMap, HashSet


def _report[
    width: Int
](n: Int, op: StringSpan, sample: Int, start: Int, queries: Int, check: UInt64):
    keep(check)
    var elapsed = perf_counter_ns() - start
    if sample >= 0:
        print(
            n,
            op,
            width,
            sample,
            Float64(elapsed) / Float64(queries),
            check,
            sep=",",
        )


def _sample[
    width: Int
](n: Int, queries: ImmSpan[UInt64, _], sample: Int) raises:
    # Width zero selects the standard library. All containers use their
    # default hash and automatic growth. Construct outside lookup timings.
    comptime lanes = max(1, width)
    var reference = Dict[UInt64, UInt64]()
    var members = Set[UInt64]()
    var lists = Dict[UInt64, List[UInt64]]()
    var table = HashMap[UInt64, UInt64, probe_width=lanes]()
    var unique = HashSet[UInt64, probe_width=lanes]()
    var groups = HashMultiMap[UInt64, UInt64, probe_width=lanes]()
    for i in range(n):
        var key = UInt64(i)
        comptime if width == 0:
            reference[key] = 3 * key + 1
            members.add(key)
        else:
            _ = table.insert(key, 3 * key + 1)
            _ = unique.insert(key)
    var total = UInt64(0)
    var start = perf_counter_ns()
    for k in queries:
        comptime if width == 0:
            if case .some(v) = reference.get(k):
                total += v
        else:
            if case .some(v) = table.get(k):
                total += v
    _report[width](n, "map", sample, start, len(queries), total)

    total = 0
    start = perf_counter_ns()
    for k in queries:
        comptime if width == 0:
            total += UInt64(k in members)
        else:
            total += UInt64(k in unique)
    _report[width](n, "set", sample, start, len(queries), total)

    start = perf_counter_ns()
    for i in range(4 * n):
        var key = UInt64(i % n)
        comptime if width == 0:
            lists.setdefault(key, List[UInt64]()).append(UInt64(i))
        else:
            groups.insert(key, UInt64(i))
    comptime if width == 0:
        keep(lists)
        total = UInt64(len(lists))
    else:
        keep(groups)
        total = UInt64(groups.distinct())
    _report[width](n, "append", sample, start, 4 * n, total)

    total = 0
    start = perf_counter_ns()
    for k in queries:
        # Use guaranteed hits so both sides can borrow in one search.
        var key = k & UInt64(n - 1)
        comptime if width == 0:
            for v in lists[key]:
                total += v
        else:
            for v in groups.values(key):
                total += v
    _report[width](n, "group", sample, start, len(queries), total)


def main() raises:
    print("n,op,width,sample,ns,checksum")
    for n in [8, 512, 32768]:
        var queries = List[UInt64](capacity=131072)
        var state = black_box(UInt64(20261223))
        for _ in range(131072):
            state = state * 6364136223846793005 + 1442695040888963407
            queries.append((state >> 32) & UInt64(2 * n - 1))
        for sample in range(-2, 7):
            comptime for width in [0, 1, 16, 32]:
                _sample[width](n, queries, sample)
