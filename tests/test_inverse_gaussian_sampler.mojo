from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan, inf, nextafter, sqrt
from datastructures import (
    InverseGaussianSampler,
    InverseGaussianDistribution,
    DistributionError,
    MT19937,
    random_bits,
)
from real_draw_model import normal_pair, check_real_draws
from continuous_model import near


def test_roots_and_selection() raises:
    for mu in [Float64(0.25), 1, 3, 100]:
        for scale in [Float64(0.25), 1, 3, 100]:
            var sampler = InverseGaussianSampler(mu, scale)
            assert_equal(sampler.from_standard(0, 0.5), mu)
            for i in range(1, 257):
                var z = Float64(i) / 64
                var small = sampler.from_standard(z, 0)
                var large = sampler.from_standard(
                    -z, nextafter(Float64(1), Float64(0))
                )
                assert_true(small <= mu and mu <= large)
                near(small * large, mu * mu, rel=3e-12)
                near(small + large, 2 * mu + mu * mu * z * z / scale, rel=3e-12)
                var p = mu / (mu + small)
                assert_equal(sampler.from_standard(z, p - 1e-8), small)
                assert_equal(sampler.from_standard(z, p + 1e-8), large)


def test_seeds_and_moments() raises:
    var s = MT19937(55)
    var t = s.copy()
    for mu in [Float64(0.5), 1, 4]:
        for scale in [Float64(1), 20]:
            var sampler = InverseGaussianSampler(mu, scale)
            for _ in range(512):
                var z = normal_pair(t)[0]
                var u = Float64(random_bits[53](t)) / 9007199254740992
                assert_equal(sampler.sample(s), sampler.from_standard(z, u))
            var law = InverseGaussianDistribution(mu, scale)
            check_real_draws(
                sampler, mu, mu**3 / scale, 15 * mu / scale, mu, law.cdf(mu)
            )
    assert_equal(s.next_word(), t.next_word())


def test_large_contrast_and_domain() raises:
    var huge = nextafter(inf[.float64](), Float64(0))
    var tiny = nextafter(Float64(0), Float64(1))
    near(
        InverseGaussianSampler(1e300, 1e-300).from_standard(2, 0),
        2.5e-301,
        rel=3e-12,
    )
    near(
        InverseGaussianSampler(huge, huge).from_standard(1e200, 0),
        huge / 1e200 / 1e200,
        rel=3e-12,
    )
    assert_equal(InverseGaussianSampler(tiny, huge).from_standard(1, 0), tiny)
    var sampler = InverseGaussianSampler(huge, huge)
    with assert_raises[DistributionError]():
        _ = sampler.from_standard(1, 0.95)
    with assert_raises[DistributionError]():
        _ = sampler.from_standard(inf[.float64](), 0.25)
    for x in [Float64(0), -1, nan[.float64](), inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = InverseGaussianSampler(x)
        with assert_raises[DistributionError]():
            _ = InverseGaussianSampler(1, x)
    for p in [Float64(-1), 1, nan[.float64](), inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = sampler.from_standard(1, p)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
