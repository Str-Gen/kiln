"""Validate each probability before measuring a batch of scalar queries."""

from std.benchmark import black_box, keep
from std.math import isfinite, exp, erfc, sqrt, lgamma, log, log1p
from std.memory import bitcast
from std.testing import assert_equal, assert_true
from std.time import perf_counter_ns
from datastructures import (
    NormalDistribution,
    BinomialDistribution,
    PoissonDistribution,
    EmpiricalCDF,
    DistributionError,
)
from timing import header, report


def _normal_queries(n: Int, mode: Int) -> List[Float64]:
    var state = UInt64(20261222)
    var data = List[Float64](capacity=n)
    for _ in range(n):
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


def _binomial_query(n: Int, mode: Int, slot: Int) -> Tuple[Float64, Int]:
    var p = Float64(0.5)
    if mode == 1:
        p = 0.0001
    elif mode == 2:
        p = 0.2
    var m = Int(Float64(n) * p)
    var s = max(1, Int(sqrt(Float64(n) * p * (1 - p))))
    var jump = slot - 8 if mode != 2 else 8 + slot
    return p, min(n, max(0, m + s * jump))


def _binomial(n: Int, mode: Int, label: StringSpan) raises:
    var (p, _) = _binomial_query(n, mode, 0)
    var dist = BinomialDistribution(n, p)
    var keys = List[Int]()
    for slot in range(16):
        var (_, k) = _binomial_query(n, mode, slot)
        keys.append(k)
        var (lower, upper) = dist.tails(k)
        var mass = dist.pmf(k)
        var prior = dist.cdf(k - 1)
        assert_equal(lower + upper, 1)
        assert_true(abs(lower - prior - mass) < 1e-12)
        # A separate log-factorial check for moderate and large n.
        # Cancellation in lgamma differences limits this check.
        var log_mass = (
            lgamma(Float64(n + 1))
            - lgamma(Float64(k + 1))
            - lgamma(Float64(n - k + 1))
            + Float64(k) * log(p)
            + Float64(n - k) * log1p(-p)
        )
        if mass > 1e-280:
            assert_true(abs(log(mass) - log_mass) < 1e-7)
        else:
            assert_true(log_mass < -640)
    var iterations = 16 * min(
        128, max(1, 1024 // max(1, Int(sqrt(Float64(n)))))
    )
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(iterations):
            var k = black_box(keys[i % 16])
            var (lower, upper) = dist.tails(k)
            checksum += _consume(lower) + 2 * _consume(upper)
        var elapsed = perf_counter_ns() - start
        report(label, n, "scalar", sample, iterations, elapsed, checksum)


def _poisson_key(n: Int, slot: Int, far: Bool) -> Int:
    var s = Int(sqrt(Float64(n)))
    return max(0, n + s * (slot + 9 if far else slot - 8))


def _poisson[mode: Int](n: Int, label: StringSpan) raises:
    var rate = Float64(n)
    var d = PoissonDistribution(rate)
    var keys = List[Int]()
    for slot in range(16):
        var k = _poisson_key(n, slot, mode == 2)
        keys.append(k)
        var (p, q) = d.tails(k)
        assert_equal(p + q, 1)
        var mass = d.pmf(k)
        if k == 0:
            _check_probability(mass, exp(-rate))
        else:
            _check_probability(mass, d.pmf(k - 1) * rate / Float64(k))
        assert_true(abs(p - d.cdf(k - 1) - mass) < 1e-12)
    var iterations = 2048 if n < 64 else (128 if n <= 65536 else 1024)
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(iterations):
            var k = black_box(keys[i % 16])
            comptime if mode == 0:
                checksum += _consume(d.cdf(k))
            elif mode == 1:
                checksum += _consume(d.pmf(k))
            else:
                checksum += _consume(d.survival(k))
        var elapsed = perf_counter_ns() - start
        report(label, n, "scalar", sample, iterations, elapsed, checksum)


def _observations(n: Int, mode: Int, variant: Int) -> List[Float64]:
    var state = UInt64(20261222 + 17 * variant)
    var data = List[Float64](capacity=n)
    for _ in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        var value = Int(state >> 32) % 65536
        if mode == 1:
            value %= 7
        elif mode == 2:
            value = 3
        data.append(Float64(value))
    return data^


def _observation_key(slot: Int, mode: Int) -> Float64:
    return Float64(slot * 517 - 1 if mode == 0 else slot % 9 - 1)


def _binary_quantile(d: EmpiricalCDF, p: Float64) raises -> Float64:
    # Original scalar baseline, including the probability check.
    if not isfinite(p) or p < 0 or p > 1:
        raise DistributionError.invalid_probability
    var n = Float64(len(d))
    var lo = 0
    var hi = len(d) - 1
    while lo < hi:
        var mid = lo + (hi - lo) // 2
        if Float64(mid + 1) / n < p:
            lo = mid + 1
        else:
            hi = mid
    return d.at_rank(lo + 1)


def _empirical(n: Int, mode: Int, name: StringSpan) raises:
    var input = _observations(n, mode, 0)
    var alternate = _observations(n, mode, 1)
    var d = EmpiricalCDF(Span(input))
    for variant in range(2):
        var data = _observations(n, mode, variant)
        var snapshot = EmpiricalCDF(Span(data))
        sort(data)
        for i in range(n):
            assert_equal(snapshot.at_rank(i + 1), data[i])
        if variant:
            continue
        var j = 0
        for slot in range(129):
            var x = _observation_key(slot, mode)
            var k = 0
            for v in data:
                k += Int(v <= x)
            assert_equal(d.cdf(x), Float64(k) / Float64(n))
            var p = Float64(slot) / 128
            while Float64(j + 1) / Float64(n) < p:
                j += 1
            assert_equal(d.quantile(p), data[j])
            assert_equal(_binary_quantile(d, p), data[j])
    var builds = max(2, min(512, 32768 // n))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(builds):
            var data = Span(input) if i % 2 == 0 else Span(alternate)
            keep(data)
            var snapshot = EmpiricalCDF(data)
            keep(snapshot)
            checksum += Int(snapshot.at_rank(n // 2 + 1))
        var elapsed = perf_counter_ns() - start
        report(
            String("empirical-build-") + name,
            n,
            "scalar",
            sample,
            builds,
            elapsed,
            checksum,
        )
    comptime for operation in range(3):
        comptime inverse = operation > 0
        var label = (
            String("empirical-inverse-" if inverse else "empirical-cdf-") + name
        )
        for sample in range(-2, 7):
            var checksum = 0
            var start = perf_counter_ns()
            for i in range(16512):
                var slot = black_box(i % 129)
                comptime if inverse:
                    var p = Float64(slot) / 128
                    var v: Float64
                    comptime if operation == 2:
                        v = _binary_quantile(d, p)
                    else:
                        v = d.quantile(p)
                    keep(v)
                    checksum += Int(v)
                else:
                    checksum += _consume(d.cdf(_observation_key(slot, mode)))
            var elapsed = perf_counter_ns() - start
            report(
                label,
                n,
                "binary" if operation == 2 else "scalar",
                sample,
                16512,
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
    for n in [8, 128, 2048, 32768, 1000000]:
        _binomial(n, 0, "binomial-center")
        _binomial(n, 1, "binomial-rare")
        _binomial(n, 2, "binomial-upper")
    for n in [1, 16, 1024, 65536, 1000000, 4294967296]:
        _poisson[0](n, "poisson-cdf")
        _poisson[1](n, "poisson-pmf")
        _poisson[2](n, "poisson-upper")
    for n in [8, 31, 256, 4097, 65536]:
        _empirical(n, 0, "uniform")
        _empirical(n, 1, "ties")
        _empirical(n, 2, "constant")
