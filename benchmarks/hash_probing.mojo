"""Measure build, lookup and replacement separately. See docs/hash-probing.md."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.sys import size_of
from std.time import perf_counter_ns
from datastructures import HashMap, HashSet


def _digest(key: UInt64) -> UInt64:
    var word = (key + 20261223) * 11400714819323198485
    word ^= word >> 29
    word *= 13787848793156543929
    return word ^ (word >> 32)


def _clustered(key: UInt64) -> UInt64:
    return _digest(key) & (UInt64.max - 31)


def _report[
    width: Int
](
    n: Int,
    distribution: StringSpan,
    operation: StringSpan,
    sample: Int,
    elapsed: Int,
    operations: Int,
    checksum: UInt64,
    capacity: Int,
    storage: Int,
):
    if sample >= 0:
        print(
            n,
            distribution,
            operation,
            width,
            sample,
            Float64(elapsed) / Float64(operations),
            checksum,
            capacity,
            storage,
            sep=",",
        )


def _lookup[
    digest: def(UInt64) thin -> UInt64, width: Int, //
](
    table: HashMap[UInt64, UInt64, digest, width],
    queries: ImmSpan[UInt64, _],
    n: Int,
    distribution: StringSpan,
    operation: StringSpan,
    sample: Int,
    storage: Int,
):
    var sum = UInt64(0)
    var start = perf_counter_ns()
    for key in queries:
        if case .some(value) = table.get(key):
            sum += value
    keep(sum)
    var elapsed = perf_counter_ns() - start
    _report[width](
        n,
        distribution,
        operation,
        sample,
        elapsed,
        len(queries),
        sum,
        table.capacity(),
        storage,
    )


def _run[
    width: Int, digest: def(UInt64) thin -> UInt64
](
    n: Int,
    distribution: StringSpan,
    sample: Int,
    hits: ImmSpan[UInt64, _],
    misses: ImmSpan[UInt64, _],
    mixed: ImmSpan[UInt64, _],
) raises:
    comptime M = HashMap[UInt64, UInt64, digest, width]
    var start = perf_counter_ns()
    var table = M()
    table.reserve(n)
    for k in range(n):
        _ = table.insert(UInt64(k), UInt64(k) * 3 + 1)
    keep(len(table))
    var elapsed = perf_counter_ns() - start
    var storage = size_of[M]() + table.capacity() * size_of[M._Storage]()
    comptime if M._grouped:
        storage += len(table._controls[0])
    _report[width](
        n,
        distribution,
        "build",
        sample,
        elapsed,
        n,
        UInt64(len(table)),
        table.capacity(),
        storage,
    )
    _lookup(table, hits, n, distribution, "hit", sample, storage)
    _lookup(table, misses, n, distribution, "miss", sample, storage)
    _lookup(table, mixed, n, distribution, "mixed", sample, storage)
    var changed = UInt64(0)
    start = perf_counter_ns()
    for k in range(0, n, 2):
        changed += UInt64(table.remove(UInt64(k)))
        var next = UInt64(k + n)
        changed += UInt64(table.insert(next, next * 3 + 1))
    keep(changed)
    elapsed = perf_counter_ns() - start
    if changed != UInt64(n):
        raise Error("hash churn count mismatch")
    _report[width](
        n,
        distribution,
        "churn",
        sample,
        elapsed,
        n,
        changed,
        table.capacity(),
        storage,
    )
    _lookup(table, mixed, n, distribution, "post_churn", sample, storage)

    comptime S = HashSet[UInt64, digest, width]
    comptime Impl = HashMap[UInt64, Bool, digest, width]
    var keys = S()
    keys.reserve(n)
    for k in range(n):
        _ = keys.insert(UInt64(k))
    var set_storage = size_of[S]() + keys.capacity() * size_of[Impl._Storage]()
    comptime if Impl._grouped:
        set_storage += len(keys._map._controls[0])
    var found = UInt64(0)
    start = perf_counter_ns()
    for key in mixed:
        found += UInt64(keys.contains(key))
    keep(found)
    elapsed = perf_counter_ns() - start
    _report[width](
        n,
        distribution,
        "set",
        sample,
        elapsed,
        len(mixed),
        found,
        keys.capacity(),
        set_storage,
    )


def _panel[
    hash_key: def(UInt64) thin -> UInt64
](n: Int, distribution: StringSpan) raises:
    comptime count = 131072
    var hits = List[UInt64](capacity=count)
    var misses = List[UInt64](capacity=count)
    var mixed = List[UInt64](capacity=count)
    var state = black_box(UInt64(20261223))
    for _ in range(count):
        state = state * 6364136223846793005 + 1442695040888963407
        var k = (state >> 32) & UInt64(n - 1)
        hits.append(k)
        misses.append(k + UInt64(n))
        mixed.append(k + UInt64(n) if (state >> 15) & 1 else k)
    for sample in range(-2, 7):
        comptime for width in [1, 8, 16, 32, 64]:
            _run[width, hash_key](
                n, distribution, sample, Span(hits), Span(misses), Span(mixed)
            )


def main() raises:
    print("n,distribution,op,width,sample,ns,checksum,capacity,storage")
    for n in [8, 512, 32768, 524288]:
        _panel[_digest](n, "spread")
    _panel[_clustered](32768, "clustered")
