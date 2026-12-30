"""Isolate seeded draws, batch transformations and mixture setup costs."""

from std.benchmark import keep
from std.collections import ImmSpan, MutSpan
from std.math import isfinite, round
from std.time import perf_counter_ns
from datastructures import (
    CauchySampler,
    HyperexponentialSampler,
    LaplaceSampler,
    LognormalSampler,
    MT19937,
    RandomSampler,
)
from timing import header, measure, report


def _draws[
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


def _transform[
    S: RandomSampler, //, width: Int
](s: S, values: ImmSpan[Float64, _]) raises -> List[Float64]:
    comptime if S == LognormalSampler:
        return rebind[LognormalSampler](s).from_standards[width](values)
    elif S == LaplaceSampler:
        return rebind[LaplaceSampler](s).from_units[width](values)
    else:
        comptime assert S == CauchySampler, "expected a supported sampler"
        return rebind[CauchySampler](s).from_units[width](values)


def _batches[
    S: RandomSampler
](name: StringSpan, s: S, values: ImmSpan[Float64, _]) raises:
    var n = len(values)
    var model = _transform[1](s, values)
    comptime for w in [1, 2, 4, 8]:
        var out = _transform[w](s, values)
        for i in range(n):
            if not (
                abs(out[i] - model[i]) <= 2e-14 * max(Float64(1), abs(model[i]))
            ):
                raise Error("coordinate mismatch")

        def run(i: Int) {imm s, values, n} -> Int:
            try:
                var result = _transform[w](s, values)
                keep(result)
                return Int(round(1024 * (result[n // 2] + result[n - 1])))
            except:
                return Int.min

        measure(name, n, String(w), max(4, 32768 // n), run)


def _mixture(n: Int) raises:
    var weights = List[Float64](capacity=n)
    var rates = List[Float64](capacity=n)
    for i in range(n):
        weights.append(Float64((17 * i + 1) % 11))
        rates.append(0.5 + Float64(i % 7) * 0.5)
    var s = HyperexponentialSampler(weights, rates)

    def construct(i: Int) {imm weights, imm rates, n} -> Int:
        try:
            var law = HyperexponentialSampler(weights, rates)
            keep(law)
            return n
        except:
            return 0

    measure("prepare", n, "native", max(2, 8192 // n), construct)

    def wait(i: Int) {imm s} -> Int:
        try:
            var u = (Float64((37 * i) % 16384) + 0.5) / 16384
            var v = (Float64(i) + 0.5) / 16384
            var t = s.from_units(u, v)
            keep(t)
            return Int(round(t * 1024))
        except:
            return Int.min

    measure("conditional", n, "native", 16384, wait)
    _draws("phases-" + String(n), s, 257)


def main() raises:
    header()
    var laplace = LaplaceSampler(1.5, 2.25)
    var cauchy = CauchySampler(1.5, 2.25)
    var lognormal = LognormalSampler(-0.5, 0.75)
    for n in [7, 33, 257, 4099]:
        _draws("laplace", laplace, n)
        _draws("cauchy", cauchy, n)
        _draws("lognormal", lognormal, n)
        var p = List[Float64](capacity=n + 1)
        var z = List[Float64](capacity=n + 1)
        p.append(0)
        z.append(0)
        for i in range(n):
            p.append((Float64((37 * i) % n) + 0.5) / Float64(n))
            z.append(Float64((37 * i) % 257 - 128) / 16)
        _batches("laplace-map", laplace, p[1:])
        _batches("cauchy-map", cauchy, p[1:])
        _batches("lognormal-map", lognormal, z[1:])
    for n in [1, 3, 17, 257, 4097]:
        _mixture(n)
