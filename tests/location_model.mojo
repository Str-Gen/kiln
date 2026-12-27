"""Shared location-scale law checks."""
from std.math import inf
from std.testing import assert_equal
from datastructures import ContinuousDistribution
from continuous_model import check_batches, near


def check_real[L: ContinuousDistribution](law: L) raises:
    assert_equal(law.quantile(0), -inf[.float64]())
    assert_equal(law.quantile(1), inf[.float64]())
    assert_equal(law.inverse_survival(0), inf[.float64]())
    assert_equal(law.inverse_survival(1), -inf[.float64]())
    check_batches(law)


def symmetric[L: ContinuousDistribution](law: L, at: Float64) raises:
    assert_equal(law.quantile(0.5), at)
    assert_equal(law.cdf(at), 0.5)
    assert_equal(law.survival(at), 0.5)
    for x in [Float64(0.01), 0.125, 0.5, 2, 12, 32, 100]:
        near(law.pdf(at + x), law.pdf(at - x))
        near(law.cdf(at - x), law.survival(at + x))
    for p in [Float64(1e-250), 1e-100, 1e-20, 1e-6, 0.01, 0.2]:
        near(law.quantile(p) - at, at - law.inverse_survival(p))
        near(law.cdf(law.quantile(p)), p)
        near(law.survival(law.inverse_survival(p)), p)
    check_real(law)
