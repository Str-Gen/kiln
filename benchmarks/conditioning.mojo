"""Fixed input workloads for condition numbers, AGM and centered fractions."""

from std.benchmark import keep
from std.collections import ImmSpan
from std.math import ldexp, round
from datastructures import (
    CenteredContinuedFraction,
    DifferentiationError,
    JetFunction,
    SummationCondition,
    TaylorJet,
    agm_many,
    evaluation_condition_number,
    jet_condition_numbers,
)
from timing import header, measure


struct _Square(JetFunction):
    @staticmethod
    def evaluate[
        order: Int, width: Int
    ](x: TaylorJet[order, width]) raises DifferentiationError -> TaylorJet[
        order, width
    ]:
        return x * x


def _case(
    terms: ImmSpan[Float64, _],
    x: ImmSpan[Float64, _],
    y: ImmSpan[Float64, _],
    z: ImmSpan[Float64, _],
    dyadic: ImmSpan[Float64, _],
) raises:
    var n = len(terms)
    var reps = max(1, 32768 // n)
    var state = SummationCondition()
    state.extend(terms)
    var cond = state.condition_number()
    var expected = agm_many(x, y)
    var extreme = agm_many(x, z)

    def estimate(rep: Int) {x, n} -> Int:
        try:
            var count = 0
            for i in range(n):
                var r = evaluation_condition_number(
                    lambda (v: Float64): v * v, x[i]
                )
                keep(r)
                count += Int(round(r.value * 1024))
            return count
        except:
            return -1

    def fractions(rep: Int) {dyadic, n} -> Int:
        try:
            var count = 0
            for i in range(n):
                var f = CenteredContinuedFraction(dyadic[i])
                keep(f)
                count += len(f)
            return count
        except:
            return -1

    if estimate(0) != n * 2048 or fractions(0) != 2 * n:
        raise Error("conditioning preflight failed")
    measure("square-slope", n, "adaptive", max(1, 4096 // n), estimate)
    measure("fraction", n, "scalar", max(1, 1024 // n), fractions)

    comptime for w in [1, 2, 4, 8]:

        def accumulate(rep: Int) {terms} -> Int:
            try:
                var s = SummationCondition()
                s.extend[w](terms)
                keep(s)
                return len(s)
            except:
                return -1

        def summation(rep: Int) {terms} -> Int:
            try:
                var s = SummationCondition()
                s.extend[w](terms)
                var r = s.condition_number()
                keep(r)
                return Int(round(r * 1024))
            except:
                return -1

        def jets(rep: Int) {x} -> Int:
            try:
                var r = jet_condition_numbers[_Square, w](x)
                keep(r)
                var count = 0
                for v in r:
                    count += Int(round(v * 1024))
                return count
            except:
                return -1

        def means(rep: Int) {x, y, n} -> Int:
            try:
                var r = agm_many[w](x, y)
                keep(r)
                return Int(round((r[0] + r[n - 1]) * 1024))
            except:
                return -1

        def wide(rep: Int) {x, z, n} -> Int:
            try:
                var r = agm_many[w](x, z)
                keep(r)
                return Int(round((r[0] + r[n - 1]) * 1024))
            except:
                return -1

        if (
            accumulate(0) != n
            or summation(0) != Int(round(cond * 1024))
            or jets(0) != 2048 * n
            or agm_many[w](x, y) != expected
            or agm_many[w](x, z) != extreme
        ):
            raise Error("conditioning width preflight failed")
        measure("accumulate", n, String(w), reps, accumulate)
        measure("sum-condition", n, String(w), reps, summation)
        measure("square-jet", n, String(w), max(1, 4096 // n), jets)
        measure("agm", n, String(w), reps, means)
        measure("agm-wide", n, String(w), max(1, 4096 // n), wide)


def main() raises:
    header()
    for n in [7, 33, 257, 4099, 65537]:
        var a: List[Float64] = [0]
        var x = a.copy()
        var y = a.copy()
        var z = a.copy()
        var dyadic = a.copy()
        for i in range(n):
            var sign = -1 if i % 4 == 0 else 1
            a.append(Float64(sign * (1 + i % 17)))
            x.append(0.5 + Float64(i % 32) / 32)
            y.append(0.125 + Float64((i * 7) % 29) / 32)
            z.append(ldexp(Float64(1), Int32(-601 - i % 401)))
            dyadic.append(
                Float64(i % 65 - 32) + ldexp(Float64(sign), Int32(-1 - i % 20))
            )
        _case(a[1:], x[1:], y[1:], z[1:], dyadic[1:])
