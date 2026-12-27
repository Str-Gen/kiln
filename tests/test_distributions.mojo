"""Probability models independent of the production evaluation algorithms."""

from std.math import factorial, log, log1p, comb, erfc, erf, exp, inf, nan, sqrt
from std.memory import bitcast
from datastructures.distributions import _empirical_index
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    DistributionError,
    NormalDistribution,
    BinomialDistribution,
    PoissonDistribution,
    EmpiricalCDF,
)


def _near(got: Float64, want: Float64, tol: Float64 = 2e-13) raises:
    var smallest = bitcast[DType.float64](UInt64(1))
    assert_true(got >= 0 and got <= 1)
    assert_true(abs(got - want) <= tol * abs(want) + 2 * smallest)


def _integral(x: Float64, panels: Int) -> Tuple[Float64, Float64]:
    # The upper tail integral after t=x+u/(1+x), u in [0,40].
    # Composite Simpson's rule, with an explicit truncation and
    # discretization estimate independent of erfc. See docs/distributions.md.
    var h = Float64(40) / Float64(panels)
    var s = Float64(0)
    var c = Float64(0)
    for i in range(panels + 1):
        var t = Float64(i) * h / (1 + x)
        var weight = 1 if i == 0 or i == panels else (2 if i % 2 == 0 else 4)
        var term = Float64(weight) * exp(-x * t - t * t / 2)
        var y = term - c
        var next = s + y
        c = (next - s) - y
        s = next
    # std.math.exp drops subnormal results on the pinned CPU path.
    # Split the exponent and round into that range only at the end.
    var root = exp(-x * x / 4)
    var factor = root * Float64(0.39894228040143267793994606) / (1 + x)
    var tail = 2 * exp(Float64(-39.5))
    return (factor * (s * h / 3)) * root, (
        factor * (tail + 40 * h * h * h * h * 50 / 180)
    ) * root


def test_normal_tails_independent_quadrature() raises:
    var standard = NormalDistribution()
    for numerator in [
        0,
        1,
        4,
        8,
        12,
        16,
        32,
        48,
        64,
        80,
        96,
        128,
        192,
        240,
        288,
        300,
        304,
        306,
        307,
        308,
        312,
    ]:
        var x = Float64(numerator) / 8
        var (want, err) = _integral(x, 131072)
        var got = standard.survival(x)
        assert_true(err <= want * 2e-13 + bitcast[DType.float64](UInt64(1)))
        if x <= 38.375:
            assert_true(want > 0)
        _near(got, want, 5e-13)
        assert_equal(got, standard.cdf(-x))
        var (p, q) = standard.tails(x)
        assert_equal(q, got)
        assert_equal(p, standard.cdf(x))
        assert_equal(p + q, 1)
    assert_true(standard.survival(9) > 0)
    assert_equal(standard.cdf(9), 1)
    assert_true(standard.survival(38) > 0)
    assert_equal(standard.survival(39), 0)


def test_normal_last_subnormal() raises:
    var standard = NormalDistribution()
    var tiny = bitcast[DType.float64](UInt64(1))
    for k in range(38460, 38495):
        var x = Float64(k) / 1000
        var (want, _) = _integral(x, 32768)
        if k == 38480:
            assert_equal(want, tiny)
        if k == 38490:
            assert_equal(want, 0)
        assert_equal(standard.survival(x), want)


def test_normal_monotonicity_symmetry_and_stdlib() raises:
    var standard = NormalDistribution()
    var shifted = NormalDistribution(17, 0.25)
    var previous = Float64(1)
    for i in range(-2560, 2561):
        var x = Float64(i) / 64
        var (p, q) = standard.tails(x)
        assert_true(q <= previous)
        previous = q
        assert_equal(p, standard.survival(-x))
        assert_equal(shifted.tails(17 + x * 0.25), (p, q))
        var u = x / sqrt(Float64(2))
        _near(p, erfc(-u) / 2, 1.1e-12)
        _near(q, erfc(u) / 2, 1.1e-12)
        if abs(x) <= 2:
            _near(p, (1 + erf(u)) / 2)
    assert_equal(standard.cdf(-0.0), 0.5)
    assert_equal(shifted.survival(17), 0.5)


def test_normal_extreme_scale_and_location() raises:
    var standard = NormalDistribution()
    var tiny = bitcast[DType.float64](UInt64(1))
    var largest = bitcast[DType.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    for scale in [tiny, largest]:
        var dist = NormalDistribution(-scale, scale)
        assert_equal(dist.tails(-scale), standard.tails(0))
        assert_equal(dist.tails(0), standard.tails(1))
        assert_equal(dist.tails(scale), standard.tails(2))
        assert_equal(
            NormalDistribution(scale, scale).tails(-scale), standard.tails(-2)
        )
    var narrow = NormalDistribution(largest, tiny)
    assert_equal(narrow.cdf(-largest), 0)
    assert_equal(narrow.survival(-largest), 1)
    assert_equal(narrow.survival(largest), 0.5)


def test_normal_invalid_inputs() raises:
    var standard = NormalDistribution()
    for bad in [
        nan[DType.float64](),
        inf[DType.float64](),
        -inf[DType.float64](),
    ]:
        with assert_raises(error=DistributionError.invalid_location):
            _ = NormalDistribution(bad, 0)
        with assert_raises(error=DistributionError.invalid_scale):
            _ = NormalDistribution(0, bad)
        with assert_raises(error=DistributionError.nonfinite_argument):
            _ = standard.cdf(bad)
        with assert_raises(error=DistributionError.nonfinite_argument):
            _ = standard.survival(bad)
    for invalid in [0.0, -0.0, -1.0]:
        with assert_raises(error=DistributionError.invalid_scale):
            _ = NormalDistribution(0, invalid)


def _ipow(value: Int, n: Int) -> Int:
    var result = 1
    for _ in range(n):
        result *= value
    return result


def test_binomial_pascal_integer_probabilities() raises:
    # Each common denominator is 8**n <= 2**60. Sum both tails exactly.
    var row = List[Int](length=21, fill=0)
    row[0] = 1
    for n in range(21):
        for a in range(9):
            var dist = BinomialDistribution(n, Float64(a) / 8)
            var total = _ipow(8, n)
            var lower = 0
            for k in range(n + 1):
                assert_equal(row[k], comb(n, k))
                var weight = row[k] * _ipow(a, k) * _ipow(8 - a, n - k)
                lower += weight
                var (p, q) = dist.tails(k)
                _near(p, Float64(lower) / Float64(total))
                _near(q, Float64(total - lower) / Float64(total))
                _near(dist.pmf(k), Float64(weight) / Float64(total))
                assert_equal(dist.cdf(k), p)
                assert_equal(dist.survival(k), q)
                assert_equal(p + q, 1)
            assert_equal(lower, total)
        if n < 20:
            for i in reversed(range(1, n + 2)):
                row[i] += row[i - 1]


def test_binomial_symmetry_and_step_sizes() raises:
    for n in [1, 2, 7, 31, 128, 255, 512]:
        for p in [0.015625, 0.25, 0.5, 0.75, 0.984375]:
            var dist = BinomialDistribution(n, p)
            var mirror = BinomialDistribution(n, 1 - p)
            var total = Float64(0)
            var previous = Float64(0)
            var last = Float64(1)
            for k in range(n + 1):
                var (lower, upper) = dist.tails(k)
                _near(lower, mirror.survival(n - 1 - k))
                _near(upper, mirror.cdf(n - 1 - k))
                assert_true(lower >= previous and upper <= last)
                var mass = dist.pmf(k)
                total += mass
                assert_true(abs(lower - previous - mass) < 2e-14)
                previous = lower
                last = upper
            assert_true(abs(total - 1) < 2e-14)


def test_binomial_rare_events_and_limits() raises:
    var tiny = bitcast[DType.float64](UInt64(1))
    var n = BinomialDistribution.MAX_TRIALS
    var rare = BinomialDistribution(n, tiny)
    assert_equal(rare.survival(0), Float64(n) * tiny)
    assert_equal(rare.pmf(1), Float64(n) * tiny)
    _near(BinomialDistribution(n, 1e-300).survival(0), Float64(n) * 1e-300)
    assert_equal(BinomialDistribution(1074, 0.5).cdf(0), tiny)
    assert_equal(BinomialDistribution(1076, 0.5).cdf(0), 0)
    assert_equal(BinomialDistribution(1074, 0.5).survival(1073), tiny)
    var fair = BinomialDistribution(n, 0.5)
    var (left, right) = fair.tails(n // 2)
    _near(left - right, fair.pmf(n // 2), 1e-12)
    var odd = BinomialDistribution(n - 1, 0.5)
    _near(odd.cdf(n // 2 - 1), 0.5)
    assert_equal(fair.cdf(0), 0)
    assert_equal(fair.survival(n - 1), 0)


def test_binomial_distant_mass_ratio() raises:
    # Binary64 0.2 is exactly 3602879701896397 / 2**54.
    # Hence p/(1-p) = (1 + 1/14411518807585587) / 4.
    # Sum logs of the rational factors, applying the correction once.
    var n = 1000000
    var m = 200000
    var k = 214400
    var total = Float64(0)
    var error = Float64(0)
    for j in range(m, k):
        var term = log1p(Float64(n - 5 * j - 4) / Float64(4 * (j + 1)))
        var adjusted = term - error
        var tmp = total + adjusted
        error = (tmp - total) - adjusted
        total = tmp
    total += Float64(k - m) * log1p(Float64(1) / 14411518807585587)
    var dist = BinomialDistribution(n, 0.2)
    var ratio = dist.pmf(k) / dist.pmf(m)
    assert_true(ratio > 0)
    assert_true(abs(log(ratio) - total) < 4e-13)


def test_binomial_domain_and_point_masses() raises:
    for n in [Int.min, -1, BinomialDistribution.MAX_TRIALS + 1, Int.max]:
        with assert_raises(error=DistributionError.invalid_trials):
            _ = BinomialDistribution(n, -1)
    for p in [
        nan[DType.float64](),
        inf[DType.float64](),
        -inf[DType.float64](),
        Float64(-0.1),
        Float64(1.1),
    ]:
        with assert_raises(error=DistributionError.invalid_probability):
            _ = BinomialDistribution(2, p)
    for n in [0, 5, BinomialDistribution.MAX_TRIALS]:
        for p in [0.0, 1.0]:
            var dist = BinomialDistribution(n, p)
            var k = 0 if p == 0 else n
            assert_equal(dist.pmf(k), 1)
            assert_equal(dist.cdf(k - 1), 0)
            assert_equal(dist.survival(k), 0)
            assert_equal(dist.cdf(Int.min), 0)
            assert_equal(dist.survival(Int.max), 0)
            assert_equal(dist.pmf(Int.min), 0)
            assert_equal(dist.pmf(Int.max), 0)


def test_poisson_factorials_and_upper_recurrence() raises:
    for rate in [0.125, 0.5, 1.0, 2.25, 5.0, 12.0, 16.0, 24.0, 64.0]:
        var dist = PoissonDistribution(rate)
        var power = Float64(1)
        var accumulated = Float64(0)
        for k in range(21):
            var mass = exp(-rate) * power / Float64(factorial(k))
            accumulated += mass
            var tail = Float64(0)
            var term = mass
            for j in range(k + 1, 513):
                term *= rate / Float64(j)
                tail += term
            var (p, q) = dist.tails(k)
            _near(p, accumulated)
            _near(q, tail)
            _near(dist.pmf(k), mass)
            assert_equal(dist.cdf(k), p)
            assert_equal(dist.survival(k), q)
            assert_equal(p + q, 1)
            power *= rate


def _direct_poisson(rate: Float64, k: Int) raises:
    # Normalize at the requested count and sum both sides directly.
    # Only use this model within four standard deviations of the mean.
    var left = Float64(1)
    var right = Float64(0)
    var w = Float64(1)
    var j = k
    while j > 0 and w >= 1e-28:
        w *= Float64(j) / rate
        left += w
        j -= 1
    w = 1
    j = k
    while w >= 1e-28:
        j += 1
        w *= rate / Float64(j)
        right += w
    var d = PoissonDistribution(rate)
    var (p, q) = d.tails(k)
    var total = left + right
    _near(p, left / total, 3e-12)
    _near(q, right / total, 3e-12)
    _near(d.pmf(k), 1 / total, 3e-12)


def test_poisson_large_threshold_and_recurrence() raises:
    for k in [100, 1024, 65534, 65535, 65536, 65537, 1000000, 1 << 32]:
        for shift in [-4, -1, 0, 1, 4]:
            var rate = Float64(k) + Float64(shift) * sqrt(Float64(k))
            _direct_poisson(rate, k)
    for k in [65536, 1000000, 1 << 32, 1 << 53, Int.max]:
        var rate = Float64(k)
        var dist = PoissonDistribution(rate)
        var previous = dist.cdf(k - 33)
        for i in reversed(range(33)):
            var (p, q) = dist.tails(k - i)
            var mass = dist.pmf(k - i)
            assert_true(p > previous)
            assert_true(abs((p - previous) - mass) < 2e-14)
            assert_equal(p + q, 1)
            previous = p
        if k >= 1 << 53:
            _near(dist.pmf(k), Float64(0.39894228040143267794) / sqrt(rate))


def test_poisson_subnormal_after_moment_sum() raises:
    # Normalize a scaled series at its mode independently of the large-k
    # Gaussian integral. Each omitted end is far smaller than one unit.
    var rate = Float64(191400.01008127938)
    var k = 208448
    var m = Int(rate)
    var scale = bitcast[.float64](UInt64(1535) << 52)
    var lower = scale
    var w = scale
    for j in reversed(range(m - 24000 + 1, m + 1)):
        w *= Float64(j) / rate
        lower += w
    w = scale
    for j in range(m + 1, k + 1):
        w *= rate / Float64(j)
        lower += w
    var mass = w
    var upper = Float64(0)
    for j in range(k + 1, k + 2001):
        w *= rate / Float64(j)
        upper += w
    var total = lower + upper
    assert_equal(bitcast[.uint64](upper / total), UInt64(9))
    var d = PoissonDistribution(rate)
    assert_equal(d.pmf(k), mass / total)
    assert_equal(d.survival(k), upper / total)


def test_poisson_tiny_rate_and_underflow() raises:
    var tiny = bitcast[DType.float64](UInt64(1))
    var largest = bitcast[DType.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    assert_equal(PoissonDistribution(tiny).pmf(1), tiny)
    assert_equal(PoissonDistribution(tiny).survival(0), tiny)
    assert_equal(PoissonDistribution(745).pmf(0), tiny)
    assert_equal(PoissonDistribution(746).pmf(0), 0)
    assert_equal(PoissonDistribution(746).cdf(0), 0)
    for k in [0, 20, 65535, 65536, Int.max]:
        var huge = PoissonDistribution(largest)
        assert_equal(huge.pmf(k), 0)
        assert_equal(huge.cdf(k), 0)
        assert_equal(huge.survival(k), 1)
    for rate in [0.0, 1.0, 1000000.0]:
        var small = PoissonDistribution(rate)
        assert_equal(small.pmf(Int.max), 0)
        assert_equal(small.cdf(Int.max), 1)
        assert_equal(small.survival(Int.max), 0)


def test_poisson_domain_and_monotonicity() raises:
    for invalid in [
        nan[DType.float64](),
        inf[DType.float64](),
        -inf[DType.float64](),
        Float64(-1),
    ]:
        with assert_raises(error=DistributionError.invalid_rate):
            _ = PoissonDistribution(invalid)
    var point = PoissonDistribution(-0.0)
    assert_equal(point.pmf(0), 1)
    assert_equal(point.pmf(1), 0)
    assert_equal(point.cdf(0), 1)
    assert_equal(point.survival(0), 0)
    for rate in [0.0, 0.125, 1.0, 7.5, 16.0, 100.0]:
        var d = PoissonDistribution(rate)
        assert_equal(d.pmf(Int.min), 0)
        assert_equal(d.cdf(-1), 0)
        assert_equal(d.survival(Int.min), 1)
        var p0 = Float64(0)
        var q0 = Float64(1)
        for k in range(301):
            var (p, q) = d.tails(k)
            assert_true(p >= p0 and q <= q0)
            p0 = p
            q0 = q


def _empirical_check(values: List[Float64]) raises:
    var n = len(values)
    var d = EmpiricalCDF(Span(values))
    assert_equal(len(d), n)
    var ordered = values.copy()
    sort(ordered)
    for i in range(n):
        assert_equal(d.at_rank(i + 1), ordered[i])
        var p = Float64(i + 1) / Float64(n)
        var bits = bitcast[.uint64](p)
        for offset in range(-1, 2):
            var q = bitcast[.float64](UInt64(Int(bits) + offset))
            if q <= 1:
                var j = 0
                while Float64(j + 1) / Float64(n) < q:
                    j += 1
                assert_equal(d.quantile(q), ordered[j])
    assert_equal(d.quantile(0), ordered[0])
    for key in range(-3, 4):
        var x = Float64(key) * 0.5
        var count = 0
        for v in values:
            count += Int(v <= x)
        assert_equal(d.rank(x), count)
        assert_equal(d.cdf(x), Float64(count) / Float64(n))
        assert_equal(d.survival(x), Float64(n - count) / Float64(n))
        if count:
            assert_true(d.quantile(d.cdf(x)) <= x)


def test_empirical_ternary_steps() raises:
    var count = 1
    for n in range(1, 9):
        count *= 3
        for word in range(count):
            var code = word
            var values = List[Float64](capacity=n)
            for _ in range(n):
                values.append(Float64(code % 3 - 1))
                code //= 3
            _empirical_check(values)
    for n in [10, 29, 100, 513, 1001]:
        var values = List[Float64](capacity=n)
        for i in range(n):
            values.append(Float64(n - i))
        _empirical_check(values)


def test_empirical_index_precision_boundaries() raises:
    for size in [
        1,
        7,
        100,
        (1 << 52) - 1,
        1 << 52,
        (1 << 52) + 1,
        (1 << 53) + 1,
        Int.max,
    ]:
        var n = Float64(size)
        for k in [1, size // 7 + 1, size // 2 + 1, size - 1, size]:
            var bits = Int(bitcast[.uint64](Float64(k) / n))
            for step in range(max(0, bits - 2), bits + 3):
                var p = bitcast[.float64](UInt64(step))
                if p > 1:
                    continue
                var pos = _empirical_index(size, p)
                assert_true(pos >= 0 and pos < size)
                assert_true(Float64(pos + 1) / n >= p)
                if pos:
                    assert_true(Float64(pos) / n < p)


def test_empirical_owned_snapshot() raises:
    var high = Float64(1.7976931348623157e308)
    var tiny = bitcast[.float64](UInt64(1))
    var values: List[Float64] = [3, high, -0.0, tiny, 0, -tiny, -high, 4]
    var snapshot = EmpiricalCDF(Span(values)[1:7])
    var other = snapshot.copy()
    assert_equal(values[1], high)
    assert_equal(values[6], -high)
    values.clear()
    assert_equal(snapshot.quantile(0), -high)
    assert_equal(other.quantile(1), high)
    assert_equal(snapshot.cdf(-tiny), 1 / Float64(3))
    assert_equal(other.rank(0), 4)
    for i in [3, 4]:
        assert_equal(bitcast[.uint64](snapshot.at_rank(i)), UInt64(0))
    assert_equal(other.at_rank(5), tiny)


def test_empirical_failure_boundaries() raises:
    var values = List[Float64]()
    with assert_raises(error=DistributionError.empty_sample):
        _ = EmpiricalCDF(Span(values))
    values.append(1)
    var d = EmpiricalCDF(Span(values))
    for k in [Int.min, -1, 0, 2, Int.max]:
        with assert_raises(error=DistributionError.invalid_rank):
            _ = d.at_rank(k)
    for p in [
        nan[.float64](),
        inf[.float64](),
        -inf[.float64](),
        -0.1,
        1.0000000000000002,
    ]:
        with assert_raises(error=DistributionError.invalid_probability):
            _ = d.quantile(p)
    for x in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        values.append(x)
        with assert_raises(error=DistributionError.nonfinite_argument):
            _ = EmpiricalCDF(Span(values))
        _ = values.pop()
        with assert_raises(error=DistributionError.nonfinite_argument):
            _ = d.cdf(x)
        with assert_raises(error=DistributionError.nonfinite_argument):
            _ = d.survival(x)
        with assert_raises(error=DistributionError.nonfinite_argument):
            _ = d.rank(x)
    assert_equal(d.at_rank(1), 1)


def test_normal_density_and_inverse() raises:
    from continuous_model import check_batches, near
    from std.math import pi

    var standard = NormalDistribution()
    check_batches(standard)
    var normal = NormalDistribution(-0.25, 2.5)
    check_batches(normal)
    near(normal.quantile(0.5), -0.25)
    near(normal.inverse_survival(0.5), -0.25)
    assert_equal(standard.quantile(0), -inf[.float64]())
    assert_equal(standard.inverse_survival(0), inf[.float64]())
    assert_equal(standard.quantile(1), inf[.float64]())
    assert_equal(standard.inverse_survival(1), -inf[.float64]())
    for z in [Float64(-12), -2, 0, 0.125, 1, 23]:
        var x = 2.5 * z - 0.25
        near(normal.pdf(x), exp(-z * z / 2) / (2.5 * sqrt(Float64(2 * pi))))
        if z > 0:
            near(normal.inverse_survival(normal.survival(x)), x)
        else:
            near(normal.quantile(normal.cdf(x)), x)
    near(standard.inverse_survival(1e-300), 37.0470962993612)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
