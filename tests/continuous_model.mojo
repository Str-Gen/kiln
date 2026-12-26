"""Shared scalar, ordered tail and offset batch checks for analytic laws."""
from std.collections import ImmSpan
from std.math import abs, inf, isfinite, nan
from std.testing import assert_equal, assert_true, assert_raises
from datastructures import ContinuousDistribution, DistributionError


def near(y: Float64, x: Float64, *, rel: Float64 = 2e-11) raises:
    if x == y:
        return
    assert_true(
        isfinite(y)
        and isfinite(x)
        and abs(y - x) <= rel * abs(x) + Float64(4e-323),
        String(t"{y} vs {x}"),
    )


def check_batches[L: ContinuousDistribution](law: L) raises:
    var xs: List[Float64] = [
        nan[.float64](),
        -1.0,
        0.0,
        0.01,
        0.125,
        0.2,
        0.25,
        0.375,
        0.5,
        0.625,
        0.875,
        1.0,
        1.125,
        1.5,
        2.0,
        2.75,
        3.0,
        4.0,
        12.0,
        128.0,
        nan[.float64](),
    ]
    var ps: List[Float64] = [
        -1,
        0,
        1e-300,
        1e-100,
        1e-20,
        1e-12,
        1e-6,
        0.001,
        0.01,
        0.0625,
        0.125,
        0.25,
        0.375,
        0.5,
        0.675,
        0.75,
        0.875,
        0.95,
        0.9999999999999999,
        1,
        2,
    ]
    var x = ImmSpan(xs)[1 : len(xs) - 1]
    var p = ImmSpan(ps)[1 : len(ps) - 1]
    var prev = Float64(0)
    var last = Float64(1)
    for v in x:
        var (a, b) = law.tails(v)
        assert_equal(a, law.cdf(v))
        assert_equal(b, law.survival(v))
        assert_true(0 <= a <= 1 and 0 <= b <= 1 and a >= prev and b <= last)
        near(a + b, 1, rel=1e-14)
        prev = a
        last = b
    comptime for w in [1, 2, 4, 8]:
        var pdf = law.pdf_many[w](x)
        var tails = law.tails_many[w](x)
        var lower = law.quantile_many[w](p)
        var upper = law.quantile_many[w, True](p)
        assert_equal(len(pdf), len(x))
        assert_equal(len(tails), len(x))
        assert_equal(len(lower), len(p))
        assert_equal(len(upper), len(p))
        for i in range(len(x)):
            near(pdf[i], law.pdf(x[i]))
            near(tails[i][0], law.cdf(x[i]))
            near(tails[i][1], law.survival(x[i]))
        for i in range(len(p)):
            near(lower[i], law.quantile(p[i]))
            near(upper[i], law.inverse_survival(p[i]))
            if i:
                assert_true(lower[i] >= lower[i - 1])
                assert_true(upper[i] <= upper[i - 1])
        assert_equal(len(law.pdf_many[w](x[:0])), 0)
        assert_equal(len(law.tails_many[w](x[:0])), 0)
        assert_equal(len(law.quantile_many[w](p[:0])), 0)
        with assert_raises():
            _ = law.tails_many[w](ImmSpan(xs)[1:])
        with assert_raises():
            _ = law.pdf_many[w](ImmSpan(xs)[1:])
        with assert_raises():
            _ = law.quantile_many[w, True](ImmSpan(ps)[1:])
    for v in [Float64(-1e-300), 1.01, inf[.float64](), nan[.float64]()]:
        with assert_raises():
            _ = law.quantile(v)
        with assert_raises():
            _ = law.inverse_survival(v)
        if not isfinite(v):
            with assert_raises():
                _ = law.pdf(v)
            with assert_raises():
                _ = law.cdf(v)
    for v in [Float64(0.01), 0.125, 0.375, 0.5, 0.875, 0.99]:
        near(law.cdf(law.quantile(v)), v)
        near(law.survival(law.inverse_survival(v)), v)


def check_positive[L: ContinuousDistribution](law: L) raises:
    assert_equal(law.pdf(-0.25), 0.0)
    assert_equal(law.cdf(0), 0.0)
    assert_equal(law.survival(-0.25), 1.0)
    assert_equal(law.quantile(0), 0.0)
    assert_equal(law.inverse_survival(1), 0.0)
    assert_equal(law.quantile(1), inf[.float64]())
    assert_equal(law.inverse_survival(0), inf[.float64]())
    check_batches(law)
