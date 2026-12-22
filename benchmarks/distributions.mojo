"""Validate each probability before measuring a batch of scalar queries."""

from std.benchmark import black_box, keep
from std.math import erfc, sqrt
from std.memory import bitcast
from std.testing import assert_equal, assert_true
from std.time import perf_counter_ns
from datastructures import NormalDistribution
from timing import header, report


def _normal_queries(n: Int, mode: Int) -> List[Float64]:
    var state = UInt64(20261222)
    var data = List[Float64](capacity=n)
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        var f = Float64(state >> 48) / 65536
        var z = 4 * f - 2
        if mode == 1:
            z = 5 + 8 * f
        elif mode == 2:
            z = 35 + 4 * f
        data.append(1.25 + 2 * z)
    return data^


def _check_probability(value: Float64, want: Float64) raises:
    assert_true(value >= 0 and value <= 1)
    assert_true(
        abs(value - want) <= 1.2e-12 * want + 2 * bitcast[.float64](UInt64(1))
    )


def _consume(value: Float64) -> Int:
    keep(value)
    return Int(value * 65536 + 0.5) + Int(value >= 2.2250738585072014e-308)


def _normal[
    upper: Bool, direct: Bool
](n: Int, mode: Int, label: StringSpan) raises:
    var queries = _normal_queries(n, mode)
    var dist = NormalDistribution(1.25, 2)
    var sign = Float64(1 if upper else -1)
    for x in queries:
        var u = ((x - 1.25) / 2) / sqrt(Float64(2))
        _check_probability(dist.cdf(x), erfc(-u) / 2)
        _check_probability(dist.survival(x), erfc(u) / 2)
    var iterations = n * max(1, 16384 // n)
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(iterations):
            var x = black_box(queries[i % n])
            var value: Float64
            comptime if direct:
                value = (
                    erfc(
                        sign
                        * ((x - 1.25) / 2)
                        * Float64(0.70710678118654752440084436)
                    )
                    / 2
                )
            elif upper:
                value = dist.survival(x)
            else:
                value = dist.cdf(x)
            checksum += _consume(value)
        var elapsed = perf_counter_ns() - start
        report(
            label,
            n,
            "stdlib" if direct else "scalar",
            sample,
            iterations,
            elapsed,
            checksum,
        )


def main() raises:
    header()
    for n in [1, 31, 1024, 16384]:
        comptime for direct in [False, True]:
            _normal[False, direct](n, 0, "normal-cdf")
            _normal[True, direct](n, 0, "normal-upper")
            _normal[True, direct](n, 1, "normal-tail")
            _normal[True, direct](n, 2, "normal-far")
