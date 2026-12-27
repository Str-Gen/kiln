from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan, inf, nextafter, sqrt
from datastructures import (
    StudentsTSampler,
    StudentsTDistribution,
    ChiSquaredSampler,
    MT19937,
    DistributionError,
)
from real_draw_model import normal_pair, check_real_draws
from continuous_model import near


def test_replayed_normal_and_chi_square() raises:
    for df in [Float64(0.125), 0.5, 1, 7, 9, 38.5]:
        var a = MT19937(20261227)
        var b = a.copy()
        var t = StudentsTSampler(df)
        var q = ChiSquaredSampler(df)
        for _ in range(2048):
            var z = normal_pair(b)[0]
            var v = q.sample(b)
            var want = z / sqrt(v / df)
            near(t.from_standard(z, v), want, rel=3e-12)
            near(t.sample(a), want, rel=3e-12)
        assert_equal(a.next_word(), b.next_word())


def test_moments_and_symmetry() raises:
    for df in [Float64(7), 12, 100, 1000]:
        check_real_draws(
            StudentsTSampler(df),
            0,
            df / (df - 2),
            6 / (df - 4),
            1,
            StudentsTDistribution(df).cdf(1),
            positive=False,
        )


def test_domains_and_extreme_ratios() raises:
    var tiny = nextafter(Float64(0), Float64(1))
    var huge = nextafter(inf[.float64](), Float64(0))
    var t = StudentsTSampler(1)
    for x in [Float64(0), -1, inf[.float64](), nan[.float64]()]:
        with assert_raises[DistributionError]():
            _ = StudentsTSampler(x)
        with assert_raises[DistributionError]():
            _ = t.from_standard(1, x)
    with assert_raises[DistributionError]():
        _ = StudentsTSampler(tiny)
    with assert_raises[DistributionError]():
        _ = t.from_standard(inf[.float64](), 1)
    with assert_raises[DistributionError]():
        _ = t.from_standard(huge, tiny)
    assert_equal(t.from_standard(0, tiny), 0)
    near(StudentsTSampler(1e300).from_standard(1e-300, 1e-300), 1, rel=3e-12)
    near(StudentsTSampler(1e-300).from_standard(-1e300, 1e300), -1, rel=3e-12)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
