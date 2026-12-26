"""Analytic Student tails, translated samples and variance policies."""

from std.collections import ImmSpan
from std.math import abs, atan, inf, isfinite, nan, sqrt
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    Alternative,
    AdaptiveVariance,
    PooledVariance,
    SampleVarianceRule,
    StatisticsError,
    StudentResult,
    WelchVariance,
    one_sample_t_test,
    paired_t_test,
    two_sample_t_test,
)


def _near(x: Float64, y: Float64) raises:
    assert_true(abs(x - y) <= 3e-12 * (1 + abs(y)), String(x, " vs ", y))


def _same(x: StudentResult, y: StudentResult) raises:
    _near(x.statistic, y.statistic)
    _near(x.p_value, y.p_value)
    _near(x.degrees_of_freedom, y.degrees_of_freedom)


def test_closed_form_tails_and_directions() raises:
    var x: List[Float64] = [0, 2]
    var two = one_sample_t_test(x)
    _near(two.statistic, 1)
    _near(two.p_value, 0.5)
    assert_equal(two.degrees_of_freedom, Float64(1))
    _near(one_sample_t_test(x, 0, .greater).p_value, 0.25)
    _near(one_sample_t_test(x, 2, .less).p_value, 0.25)
    _near(one_sample_t_test(x, 2, .greater).p_value, 0.75)
    _near(one_sample_t_test(x, 1).p_value, 1)
    _near(one_sample_t_test(x, 1, .less).p_value, 0.5)
    # With df=1 we integrate the Cauchy density, with df=2 the
    # antiderivative is t/(2 sqrt(2+t²)) up to a constant.
    for i in range(-50, 51):
        var t = Float64(i) / 8
        var a = one_sample_t_test(t, 2, 2)
        var b = one_sample_t_test(t, 3, 3)
        _near(a.p_value, 1 - 2 * atan(abs(t)) / Float64(3.141592653589793))
        _near(b.p_value, 1 - abs(t) / sqrt(2 + t * t))
    _near(one_sample_t_test(Float64(2.2281388519649385), 11, 11).p_value, 0.05)
    _near(one_sample_t_test(Float64(12.706204736432095), 2, 2).p_value, 0.05)
    _near(
        one_sample_t_test(
            Float64(1.959963984540054), 1e15, 1000000000000000
        ).p_value,
        0.05,
    )


def _manual(data: ImmSpan[Float64, _]) -> Tuple[Float64, Float64]:
    var n = Float64(len(data))
    var sum = Float64(0)
    var sumsq = Float64(0)
    for x in data:
        sum += x
        sumsq += x * x
    return sum / n, (sumsq - sum * sum / n) / (n - 1)


def test_welch_pooled_and_adaptive() raises:
    var x: List[Float64] = [1, 2, 3, 4, 5]
    var y: List[Float64] = [0, 10, 20, 30]
    var z: List[Float64] = [1, 3, 4, 6]
    var a = two_sample_t_test(x, y)
    var b = two_sample_t_test(x, y, PooledVariance())
    var u = Float64(2.5) / 5
    var v = Float64(500) / 3 / 4
    _near(a.statistic, -12 / sqrt(u + v))
    _near(a.degrees_of_freedom, (u + v) * (u + v) / (u * u / 4 + v * v / 3))
    _near(b.statistic, -12 / sqrt(Float64(510) / 7 * 0.45))
    _near(b.degrees_of_freedom, 7)
    _same(a, two_sample_t_test(x, y, WelchVariance()))
    _same(a, two_sample_t_test(x, y, AdaptiveVariance()))
    _same(
        two_sample_t_test(x, z, PooledVariance()),
        two_sample_t_test(x, z, AdaptiveVariance()),
    )
    var c: List[Float64] = [1, 1]
    _same(two_sample_t_test(x, c), one_sample_t_test(x, 1))
    var swapped = two_sample_t_test(y, x)
    _near(swapped.statistic, -a.statistic)
    _near(swapped.p_value, a.p_value)
    _near(
        two_sample_t_test(y, x, WelchVariance(), Alternative.greater).p_value,
        a.p_value / 2,
    )


struct _Conservative(SampleVarianceRule):
    def __init__(out self):
        pass

    def estimate(
        self, l: Float64, r: Float64, n: Int, m: Int
    ) -> Tuple[Float64, Float64]:
        return sqrt(l / Float64(n) + r / Float64(m)), Float64(min(n, m) - 1)


struct _Invalid(SampleVarianceRule):
    def __init__(out self):
        pass

    def estimate(
        self, l: Float64, r: Float64, n: Int, m: Int
    ) -> Tuple[Float64, Float64]:
        return l + r, Float64(n - m)


def test_custom_rule_and_degeneracy() raises:
    var x: List[Float64] = [0, 1, 2, 3]
    var y: List[Float64] = [2, 3, 4, 5]
    var custom = two_sample_t_test(x, y, _Conservative())
    _near(custom.statistic, two_sample_t_test(x, y).statistic)
    _near(custom.degrees_of_freedom, 3)
    with assert_raises(error=StatisticsError.invalid_rule):
        _ = two_sample_t_test(x, y, _Invalid())
    with assert_raises(error=StatisticsError.constant_sample):
        _ = paired_t_test(x, y)
    var c: List[Float64] = [2, 2, 2]
    with assert_raises(error=StatisticsError.constant_sample):
        _ = two_sample_t_test(c, c)
    with assert_raises(error=StatisticsError.constant_sample):
        _ = one_sample_t_test(c, 2)


def test_offsets_and_paired_differences() raises:
    var a = List[Float64]()
    var b = List[Float64]()
    var delta = List[Float64]()
    for i in range(142):
        var x = Float64(i % 13 - 6)
        var y = Float64((17 * i + 5) % 23 - 11)
        a.append(x)
        b.append(y)
        delta.append(x - y)
    for n in [2, 3, 4, 5, 7, 8, 9, 15, 16, 17, 31, 32, 33, 65, 136]:
        var x = ImmSpan(a)[1 : 1 + n]
        var y = ImmSpan(b)[3 : 3 + n]
        var (mean, variance) = _manual(x)
        var expected = one_sample_t_test(mean, variance, n, Float64(1))
        var diff = one_sample_t_test(ImmSpan(delta)[1 : 1 + n])
        var pair = two_sample_t_test(x, y)
        comptime for w in [1, 2, 4, 8]:
            _same(one_sample_t_test[w](x, 1), expected)
            _same(two_sample_t_test[w](x, y), pair)
            _same(paired_t_test[w](x, ImmSpan(b)[1 : 1 + n]), diff)


def test_common_offsets_minima_and_extreme_ratios() raises:
    var h = Float64(9007199254740992)
    var shifted: List[Float64] = [h, h + 2]
    _near(one_sample_t_test(shifted, h).statistic, 1)
    var flat: List[Float64] = [h, h]
    _near(two_sample_t_test(shifted, flat).statistic, 1)
    var m = Float64.max_finite
    var a: List[Float64] = [-m, m, m, -m]
    var b: List[Float64] = [m, 0, -m, m]
    var d: List[Float64] = [-2, 1, 2, -2]
    _same(paired_t_test[4](a, b), one_sample_t_test(d))
    var huge: List[Float64] = [-m, m]
    _near(one_sample_t_test(huge, m).statistic, -1)
    var small = Float64(5e-324)
    var tiny: List[Float64] = [0, small]
    _near(one_sample_t_test(tiny).statistic, 1)
    # For two degrees of freedom the two-sided tail is asymptotic
    # to 1/t². Here t² overflows and the answer is subnormal.
    var sub = one_sample_t_test(Float64(1e155), 3, 3)
    _near(sub.p_value / Float64(1e-310), 1)
    var tail = one_sample_t_test(Float64(1e160), 2, 2)
    assert_true(isfinite(tail.statistic))
    _near(tail.p_value * 1e160, 0.6366197723675814)


def test_invalid_inputs() raises:
    var e = List[Float64]()
    var x: List[Float64] = [1, 2, 3]
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = one_sample_t_test(e)
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = two_sample_t_test(x, ImmSpan(x)[:1])
    with assert_raises(error=StatisticsError.length_mismatch):
        _ = paired_t_test[4](x, e)
    with assert_raises(error=StatisticsError.invalid_variance):
        _ = one_sample_t_test(Float64(0), -1, 4)
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = one_sample_t_test(Float64(0), 1, 1)
    with assert_raises(error=StatisticsError.nonfinite_input):
        _ = one_sample_t_test(x, inf[.float64]())
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        x[2] = bad
        with assert_raises(error=StatisticsError.nonfinite_input):
            _ = two_sample_t_test[2](x, x)
        with assert_raises(error=StatisticsError.nonfinite_input):
            _ = paired_t_test[4](x, x)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
