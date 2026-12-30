"""Time seeded sampling into preallocated buffers, including a checksum."""
from std.benchmark import keep
from timing import report
from std.math import isfinite
from std.time import perf_counter_ns
from std.collections import MutSpan
from datastructures import MT19937, RandomSampler


def header():
    print("mode,n,sample,reps,ns,checksum")


def measure_count[
    S: RandomSampler
](mode: Int, n: Int, sampler: S) raises where S.Output == Int:
    var reps = max(4, 32768 // n)
    var data = List[Int](length=n, fill=0)
    for j in range(-2, 7):
        var stream = MT19937(UInt32(20261227 + mode))
        var total = UInt64(0)
        var begin = perf_counter_ns()
        for _ in range(reps):
            sampler.sample_into(
                stream, rebind[MutSpan[S.Output, origin_of(data)]](Span(data))
            )
            keep(data)
            for x in data:
                total += UInt64(x)
        var elapsed = perf_counter_ns() - begin
        keep(total)
        if j >= 0:
            print(
                mode,
                n,
                j,
                reps,
                Float64(elapsed) / Float64(reps),
                total,
                sep=",",
            )


def measure_real[
    S: RandomSampler
](mode: Int, n: Int, sampler: S) raises where S.Output == Float64:
    var reps = max(4, 32768 // n)
    var data = List[Float64](length=n, fill=0)
    for j in range(-2, 7):
        var stream = MT19937(UInt32(20261227 + mode))
        var total = Float64(0)
        var begin = perf_counter_ns()
        for _ in range(reps):
            sampler.sample_into(
                stream, rebind[MutSpan[S.Output, origin_of(data)]](Span(data))
            )
            keep(data)
            for x in data:
                total += x
        var elapsed = perf_counter_ns() - begin
        keep(total)
        if j >= 0:
            print(
                mode,
                n,
                j,
                reps,
                Float64(elapsed) / Float64(reps),
                total,
                sep=",",
            )


def measure_finite[
    S: RandomSampler
](name: StringSpan, sampler: S, n: Int) raises where S.Output == Float64:
    # Each timed batch starts at the same seed. The two implementations
    # consume different numbers of words. Keep every generated value and
    # compare finite counts here, with distribution checks outside timing.
    var data = List[Float64](length=n + 2, fill=-1)
    var reps = max(4, 32768 // n)
    for j in range(-2, 7):
        var stream = MT19937(20261230)
        var count = 0
        var start = perf_counter_ns()
        for _ in range(reps):
            sampler.sample_into(
                stream,
                rebind[MutSpan[S.Output, origin_of(data)]](
                    Span(data)[1 : n + 1]
                ),
            )
            keep(data)
            for i in range(1, n + 1):
                count += Int(isfinite(data[i]))
        var elapsed = perf_counter_ns() - start
        if count != reps * n or data[0] != -1 or data[n + 1] != -1:
            raise Error("invalid draw or overwritten endpoint")
        report(name, n, "native", j, reps, elapsed, count)
