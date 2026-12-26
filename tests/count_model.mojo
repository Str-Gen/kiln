"""Inverse inequalities and shifted batches shared by integer distributions."""
from std.collections import ImmSpan
from std.testing import assert_equal, assert_true, assert_raises
from std.math import nan, inf
from datastructures import CountDistribution, DistributionError
from continuous_model import near


def jumps[L: CountDistribution](law: L, p: Float64) raises:
    var (first, _) = law.support()
    var i = law.quantile(p)
    var j = law.inverse_survival(p)
    assert_true(i >= first and j >= first)
    assert_true(law.cdf(i) >= p)
    assert_true(i == first or law.cdf(i - 1) < p)
    assert_true(law.survival(j) <= p)
    assert_true(j == first or law.survival(j - 1) > p)


def check_counts[L: CountDistribution](law: L) raises:
    var (first, last) = law.support()
    assert_equal(law.quantile(0), first)
    assert_equal(law.inverse_survival(1), first)
    if last:
        assert_equal(law.quantile(1), last.value())
        assert_equal(law.inverse_survival(0), last.value())
    else:
        with assert_raises[DistributionError]():
            _ = law.quantile(1)
        with assert_raises[DistributionError]():
            _ = law.inverse_survival(0)
    for invalid in [Float64(-0.25), 1.25, inf[.float64](), nan[.float64]()]:
        with assert_raises[DistributionError]():
            _ = law.quantile(invalid)
        with assert_raises[DistributionError]():
            _ = law.inverse_survival(invalid)
    var k: List[Int] = [
        77,
        Int.min,
        -2,
        -1,
        0,
        1,
        2,
        3,
        4,
        7,
        9,
        13,
        16,
        19,
        45,
        999,
        Int.max,
    ]
    var ps: List[Float64] = [
        nan[.float64](),
        1e-250,
        1e-12,
        0.01,
        0.25,
        0.5,
        0.675,
        0.75,
        0.875,
        0.999999999,
    ]
    var points = ImmSpan(k)[1:]
    var p = ImmSpan(ps)[1:]
    for v in p:
        jumps(law, v)
    comptime for w in [1, 2, 4, 8]:
        var mass = law.pmf_many[w](points)
        var tails = law.tails_many[w](points)
        assert_equal(len(mass), len(points))
        assert_equal(len(tails), len(points))
        var previous = Float64(0)
        for i in range(len(points)):
            var (a, b) = tails[i]
            assert_true(a >= previous and a <= 1 and b >= 0 and b <= 1)
            near(a + b, 1)
            assert_equal(mass[i], law.pmf(points[i]))
            assert_equal(a, law.cdf(points[i]))
            assert_equal(b, law.survival(points[i]))
            previous = a
        assert_equal(len(law.pmf_many[w](points[:0])), 0)
        assert_equal(len(law.tails_many[w](points[:0])), 0)
        var lower = law.quantile_many[w](p)
        var upper = law.quantile_many[w, True](p)
        for i in range(len(p)):
            assert_equal(lower[i], law.quantile(p[i]))
            assert_equal(upper[i], law.inverse_survival(p[i]))
        assert_equal(len(law.quantile_many[w](p[:0])), 0)
        with assert_raises[DistributionError]():
            _ = law.quantile_many[w](ps)


def choose(n: Int, k: Int) -> Int:
    if k < 0 or k > n:
        return 0
    var c = 1
    for i in range(min(k, n - k)):
        c = c * (n - i) // (i + 1)
    return c
