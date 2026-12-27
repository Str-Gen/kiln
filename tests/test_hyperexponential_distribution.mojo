from std.collections import ImmSpan
from std.math import inf, nan, exp, expm1, log, sqrt
from std.testing import TestSuite, assert_raises
from datastructures import HyperexponentialDistribution, ExponentialDistribution
from continuous_model import near, check_positive


def test_normalized_owned_mixture() raises:
    var weights: List[Float64] = [0, 1e308, 1e308, 0]
    var rates: List[Float64] = [-1, 1, 2, 7]
    var d = HyperexponentialDistribution(
        ImmSpan(weights)[1:], ImmSpan(rates)[1:]
    )
    weights.clear()
    rates.clear()
    var twin = d.copy()
    check_positive(d)
    near(d.mean(), 0.75)
    near(d.variance(), 0.6875)
    for x in [Float64(0), 1e-180, 0.125, 1, 8, 90, 730]:
        var single = exp(-0.5 * x) * exp(-0.5 * x)
        near(d.pdf(x), 0.5 * single + single * single)
        near(twin.survival(x), 0.5 * (single + single * single))
        near(d.cdf(x), -0.5 * (expm1(-x) + expm1(-2 * x)))
    for p in [Float64(1e-280), 0.01, 0.5, 0.75]:
        var y = 4 * p / (1 + sqrt(1 + 8 * p))
        near(d.inverse_survival(p), -log(y))
        near(d.cdf(d.quantile(p)), p)


def test_separated_rates_and_single_active_component() raises:
    var w: List[Float64] = [1, 0, 3]
    var r: List[Float64] = [1e-125, 1, 1e125]
    var d = HyperexponentialDistribution(w, r)
    near(d.pdf(0), 0.75e125)
    near(d.survival(1), 0.25)
    near(d.cdf(1), 0.75)
    near(d.quantile(0.375), log(Float64(2)) * 1e-125)
    near(d.inverse_survival(0.125), log(Float64(2)) * 1e125)
    w[0] = 0
    var e = HyperexponentialDistribution(w, r)
    var only = ExponentialDistribution(r[2])
    for p in [Float64(0.025), 0.25, 0.75]:
        near(e.quantile(p), only.quantile(p))
        near(e.inverse_survival(p), only.inverse_survival(p))
    near(e.pdf(750e-125), exp(log(Float64(1e125)) - 750))


def test_median_between_rates() raises:
    # At the median of this equal mixture, the small direct terms
    # satisfy exp(-fast*x) = -expm1(-slow*x).
    var weights: List[Float64] = [1, 1]
    var rates: List[Float64] = [1e-125, 1e125]
    var d = HyperexponentialDistribution(weights, rates)
    var x = d.quantile(0.5)
    near(exp(-rates[1] * x), -expm1(-rates[0] * x))
    near(x, d.inverse_survival(0.5))
    rates.reverse()
    var reverse = HyperexponentialDistribution(weights, rates)
    near(reverse.quantile(0.5), x)


def test_finite_density_at_largest_rate() raises:
    for count in range(1, 65):
        var weights = List[Float64](length=count, fill=1)
        var rates = List[Float64](
            length=count, fill=Float64(1.7976931348623157e308)
        )
        var d = HyperexponentialDistribution(weights, rates)
        near(d.pdf(0), rates[0])
        near(d.cdf(1e-308), -expm1(-rates[0] * 1e-308))
    var tiny: List[Float64] = [1e-240, 1e280]
    var modes: List[Float64] = [1e300, 1e-280]
    var scaled = HyperexponentialDistribution(tiny, modes)
    near(scaled.pdf(0), 1e-220)


def test_invalid_pairs() raises:
    var w: List[Float64] = [0, 1, 3]
    var r: List[Float64] = [1, 2, 3]
    with assert_raises():
        _ = HyperexponentialDistribution(ImmSpan(w)[:0], ImmSpan(r)[:0])
    with assert_raises():
        _ = HyperexponentialDistribution(w, ImmSpan(r)[:2])
    with assert_raises():
        _ = HyperexponentialDistribution(ImmSpan(w)[:1], ImmSpan(r)[:1])
    for bad in [Float64(-1), nan[.float64](), inf[.float64]()]:
        w[0] = bad
        with assert_raises():
            _ = HyperexponentialDistribution(w, r)
        w[0] = 0
        r[0] = bad
        with assert_raises():
            _ = HyperexponentialDistribution(w, r)
    r[0] = 0
    with assert_raises():
        _ = HyperexponentialDistribution(w, r)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
