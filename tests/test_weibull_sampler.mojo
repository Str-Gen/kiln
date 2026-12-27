from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan, inf, nextafter, log, log1p, sqrt, exp, pi
from datastructures import (
    WeibullSampler,
    MT19937,
    DistributionError,
    random_bits,
)
from real_draw_model import check_real_draws
from continuous_model import near


def test_seeded_inverse() raises:
    for shape in [Float64(0.25), 0.5, 1, 2, 3.75, 50]:
        var s = WeibullSampler(shape, 7)
        var a = MT19937(785)
        var b = a.copy()
        for _ in range(2048):
            var u = Float64(random_bits[53](b)) / 9007199254740992
            var got = s.sample(a)
            assert_equal(got, s.from_unit(u))
            near(got, 7 * (-log1p(-u)) ** (1 / shape), rel=3e-12)
        assert_equal(a.next_word(), b.next_word())


def test_moments() raises:
    check_real_draws(WeibullSampler(1, 2), 2, 4, 6, 2, 1 - exp(Float64(-1)))
    var p = Float64(pi)
    var v = 1 - p / 4
    var e = (-6 * p * p + 24 * p - 16) / ((4 - p) * (4 - p))
    check_real_draws(
        WeibullSampler(2), sqrt(p) / 2, v, e, 1, 1 - exp(Float64(-1))
    )


def test_small_inputs_and_limits() raises:
    var tiny = nextafter(Float64(0), Float64(1))
    var s = WeibullSampler(2)
    assert_equal(s.from_unit(0), 0)
    near(s.from_unit(tiny), sqrt(tiny), rel=3e-12)
    near(WeibullSampler(1, 1e300).from_unit(1e-300), 1, rel=3e-12)
    near(WeibullSampler(0.5, 1e300).from_unit(1e-250), 1e-200, rel=3e-12)
    assert_equal(WeibullSampler(tiny).from_unit(0.5), 0)
    with assert_raises[DistributionError]():
        _ = WeibullSampler(tiny).from_unit(0.9)
    for x in [Float64(0), -1, nan[.float64](), inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = WeibullSampler(x)
        with assert_raises[DistributionError]():
            _ = WeibullSampler(1, x)
    for x in [Float64(1), -1, nan[.float64](), inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = s.from_unit(x)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
