from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan, inf, exp
from datastructures import (
    PoissonDistribution,
    PoissonSampler,
    DistributionError,
    RandomSampler,
    RandomWordEngine,
)
from draw_model import Words, verify_draws


@fieldwise_init
struct Die(RandomSampler):
    comptime Output = UInt8

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> UInt8:
        return UInt8(engine.next_word() & 7) + 1


def test_custom_sampler_and_points() raises:
    var w = Words(0, Words.max_word, 0)
    assert_equal(PoissonSampler(0).sample(w), 0)
    assert_equal(w.calls, 0)
    var faces = Array[UInt8, 3](fill=0)
    Die().sample_into(w, Span(faces))
    assert_equal(w.calls, 3)
    assert_equal(faces[0], 1)
    assert_equal(faces[1], 8)
    assert_equal(faces[2], 1)
    for p in [Float64(-1), 1099511627777.0, nan[.float64](), inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = PoissonSampler(p)


def test_inversion_and_rejection_boundaries() raises:
    for rate in [Float64(0.125), 1, 9.9999, 10, 11, 101, 50000]:
        var cut = Int(rate)
        verify_draws(
            PoissonSampler(rate),
            rate,
            rate,
            1 / rate,
            cut,
            PoissonDistribution(rate).cdf(cut),
        )
    var m = Float64(1099511627776)
    verify_draws(PoissonSampler(m), m, m, 1 / m, Int(m), 0.50000025364)
    var w = Words(Words.max_word, 0, 0)
    with assert_raises[DistributionError]():
        _ = PoissonSampler(10).sample(w)
    assert_equal(w.calls, 512)


def test_uniform_grid_and_largest_word() raises:
    var law = PoissonSampler(2)
    var counts = Array[Int, 16](fill=0)
    for i in range(4096):
        var w = Words(UInt64(2 * i + 1) << 40, 0, 0)
        counts[law.sample(w)] += 1
        assert_equal(w.calls, 1)
    var mass = exp(Float64(-2))
    for k in range(16):
        assert_true(abs(Float64(counts[k]) - mass * 4096) < 1.001)
        mass *= 2 / Float64(k + 1)
    var end = Words(Words.max_word, Words.max_word, 0)
    assert_equal(PoissonSampler(1).sample(end), 17)
    assert_equal(PoissonSampler(9.5).sample(end), 44)


def test_large_displacement_and_log_probability() raises:
    var law = PoissonSampler(1099511627776)
    # The unrounded candidate is immediately below a unit boundary.
    var first = Words(4717351647391031, 0, 0)
    assert_equal(law.sample(first), 1099512033224)
    assert_equal(first.calls, 1)
    # A proposal just outside the true acceptance region would pass
    # after cancellation in the absolute log mass at this scale.
    var bad = Words(8813302584130720, 5973516789024334, 0)
    with assert_raises[DistributionError]():
        _ = law.sample(bad)
    assert_equal(bad.calls, 512)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
