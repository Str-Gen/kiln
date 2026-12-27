"""Common support, density integral and batch checks for bounded laws."""
from std.testing import assert_equal
from datastructures import ContinuousDistribution
from continuous_model import check_batches


def check_bounds[
    L: ContinuousDistribution
](law: L, a: Float64, b: Float64) raises:
    assert_equal(law.pdf(a - 1), 0.0)
    assert_equal(law.pdf(b + 1), 0.0)
    assert_equal(law.cdf(a), 0.0)
    assert_equal(law.cdf(b), 1.0)
    assert_equal(law.survival(a), 1.0)
    assert_equal(law.survival(b), 0.0)
    assert_equal(law.quantile(0), a)
    assert_equal(law.quantile(1), b)
    assert_equal(law.inverse_survival(0), b)
    assert_equal(law.inverse_survival(1), a)
    check_batches(law)


def integrate[
    L: ContinuousDistribution
](law: L, a: Float64, b: Float64) raises -> Float64:
    # Two-point Gauss rule on each subinterval. Integrate constants
    # through cubics exactly in real arithmetic.
    var step = (b - a) / 256
    var acc = Float64(0)
    for i in range(256):
        var x = a + step * (Float64(i) + 0.5)
        var r = step * 0.2886751345948129
        acc += law.pdf(x - r) + law.pdf(x + r)
    return acc * step * 0.5
