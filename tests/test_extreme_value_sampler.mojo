from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan, inf, nextafter, log, exp, pi, isfinite
from datastructures import ExtremeValueSampler, DistributionError, MT19937
from real_draw_model import check_real_draws, midpoint
from draw_model import Words
from continuous_model import near


def test_moments_and_inverse() raises:
    var s = MT19937(312)
    var t = s.copy()
    for a in [Float64(-17), 0, 100]:
        for b in [Float64(0.125), 4]:
            var sampler = ExtremeValueSampler(a, b)
            check_real_draws(
                sampler,
                a + 0.57721566490153286 * b,
                b * b * pi * pi / 6,
                2.4,
                a,
                exp(Float64(-1)),
                positive=False,
            )
            for _ in range(1024):
                var u = midpoint(t)
                var x = sampler.sample(s)
                assert_equal(x, sampler.from_unit(u))
                near(exp(-exp(-(x - a) / b)), u, rel=3e-12)
    assert_equal(s.next_word(), t.next_word())


def test_open_extremes() raises:
    var law = ExtremeValueSampler()
    var tiny = nextafter(Float64(0), Float64(1))
    var high = nextafter(Float64(1), Float64(0))
    near(law.from_unit(tiny), -log(-log(tiny)), rel=3e-12)
    near(law.from_unit(high), -log(-log(high)), rel=3e-12)
    var w = Words(0, Words.max_word, 0)
    var first = law.sample(w)
    var last = law.sample(w)
    assert_true(first < 0 and isfinite(first))
    assert_equal(last, law.from_unit(high))
    assert_equal(w.calls, 2)
    var huge = nextafter(inf[.float64](), Float64(0))
    with assert_raises[DistributionError]():
        _ = ExtremeValueSampler(0, huge).from_unit(high)
    var v = ExtremeValueSampler(-huge, huge).from_unit(exp(-exp(Float64(-1.5))))
    assert_true(v > 0 and isfinite(v))


def test_domain() raises:
    var law = ExtremeValueSampler()
    for p in [Float64(-1), 0, 1, nan[.float64](), inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = law.from_unit(p)
    for x in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = ExtremeValueSampler(x)
        with assert_raises[DistributionError]():
            _ = ExtremeValueSampler(1, x)
    with assert_raises[DistributionError]():
        _ = ExtremeValueSampler(1, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
