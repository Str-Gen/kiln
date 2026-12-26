"""Known population variance, direct tails and scaled mean differences."""

from std.collections import ImmSpan
from std.math import erfc, inf, nan, sqrt
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    Alternative,
    MeanTestResult,
    NormalDistribution,
    StatisticsError,
    one_sample_z_test,
    two_sample_z_test,
)


def _near(x: Float64, y: Float64) raises:
    assert_true(abs(x - y) <= 3e-12 * (1 + abs(y)), String(x, " vs ", y))


def _reference(r: MeanTestResult, z: Float64) raises:
    _near(r.statistic, z)
    var normal = NormalDistribution()
    _near(r.p_value, 2 * normal.survival(abs(z)))
    _near(r.p_value, erfc(abs(z) / sqrt(Float64(2))))


def test_population_variance_and_direction() raises:
    var x: List[Float64] = [3, 3, 3, 3]
    _reference(one_sample_z_test(x, 4, 2), 1)
    _reference(one_sample_z_test(Float64(3), 4, 4, 2), 1)
    var y: List[Float64] = [1, 1]
    _reference(two_sample_z_test(x, y, 4, 6), 1)
    var a = two_sample_z_test(x, y, 4, 6, .greater)
    var b = two_sample_z_test(y, x, 6, 4, .less)
    _near(a.p_value, b.p_value)
    _near(a.p_value, 0.15865525393145707)
    assert_equal(one_sample_z_test(x, 4, 3).p_value, Float64(1))
    assert_equal(
        one_sample_z_test(x, 4, 3, Alternative.greater).p_value, Float64(0.5)
    )


def test_all_widths_and_unequal_lengths() raises:
    var x = List[Float64]()
    var y = List[Float64]()
    for i in range(330):
        x.append(Float64(5 * i % 17 - 8) / 4)
        y.append(Float64(13 * i % 31 - 15) / 4)
    for n in [1, 2, 3, 7, 8, 9, 15, 16, 17, 31, 32, 33, 127, 321]:
        var a = ImmSpan(x)[1 : 1 + n]
        var b = ImmSpan(y)[3 : 6 + n]
        var sa = Float64(0)
        var sb = Float64(0)
        for v in a:
            sa += v
        for v in b:
            sb += v
        var left = sa / Float64(n)
        var right = sb / Float64(n + 3)
        var expected = (left - right) / sqrt(
            5 / Float64(n) + 0.75 / Float64(n + 3)
        )
        comptime for w in [1, 2, 4, 8]:
            _reference(
                one_sample_z_test[w](a, 5, 0.125),
                (left - 0.125) * sqrt(Float64(n) / 5),
            )
            _reference(two_sample_z_test[w](a, b, 5, 0.75), expected)


def test_large_offsets_nonzero_extreme_tail_and_tiny_variance() raises:
    var h = Float64(9007199254740992)
    var x: List[Float64] = [h, h + 2]
    var y: List[Float64] = [h, h]
    _reference(one_sample_z_test(x, 2, h), 1)
    _reference(two_sample_z_test(x, y, 1, 1), 1)
    var a: List[Float64] = [Float64.max_finite, -Float64.max_finite]
    _reference(one_sample_z_test(a, 4), 0)
    var b: List[Float64] = [Float64.max_finite]
    var c: List[Float64] = [-Float64.max_finite]
    var z = two_sample_z_test(b, c, Float64.max_finite, Float64.max_finite)
    _near(z.statistic / sqrt(Float64.max_finite), sqrt(Float64(2)))
    assert_equal(z.p_value, Float64(0))
    var small = Float64(5e-324)
    var r = one_sample_z_test(sqrt(small), small, 4)
    _reference(r, 2)
    var tiny = one_sample_z_test(Float64(38), 1, 1)
    assert_true(tiny.p_value > 0)
    _near(tiny.p_value / Float64(5.770856720137569e-316), 1)
    var outlier = one_sample_z_test(Float64(12), 1, 1, 0, Alternative.greater)
    assert_true(outlier.p_value > 0)
    _near(outlier.p_value / Float64(1.776482112077679e-33), 1)


def test_extreme_cancellation_with_known_small_error() raises:
    # Scaling by the largest observation alone erases the entire
    # small contrast. The observation order must not affect its sign.
    var big = Float64(1e300)
    var tiny = Float64(1e-100)
    var x: List[Float64] = [big, tiny, -big]
    var permuted: List[Float64] = [tiny, -big, big]
    var y: List[Float64] = [big, -big, -tiny, 0]
    var zero: List[Float64] = [big, -big, 0, 0]
    comptime for w in [1, 2, 4, 8]:
        _reference(one_sample_z_test[w](x, 1e-200), 1 / sqrt(Float64(3)))
        _reference(
            one_sample_z_test[w](permuted, 1e-200, tiny), -2 / sqrt(Float64(3))
        )
        _reference(
            two_sample_z_test[w](x, y, 1e-200, 1e-200), sqrt(Float64(7) / 12)
        )
        _reference(
            two_sample_z_test[w](y, x, 1e-200, 1e-200), -sqrt(Float64(7) / 12)
        )
        _reference(two_sample_z_test[w](x, permuted, 1e-200, 1e-200), 0)
        _reference(one_sample_z_test[w](zero, 1e-200), 0)


def test_invalid_samples_and_scales() raises:
    var x: List[Float64] = [3]
    var empty = List[Float64]()
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = one_sample_z_test(empty, 1)
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = two_sample_z_test(x, empty, 1, 1)
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = one_sample_z_test(Float64(1), 4, 0)
    for v in [Float64(0), Float64(-1), nan[.float64](), inf[.float64]()]:
        with assert_raises(error=StatisticsError.invalid_variance):
            _ = one_sample_z_test(x, v)
        with assert_raises(error=StatisticsError.invalid_variance):
            _ = two_sample_z_test(x, x, 1, v)
    with assert_raises(error=StatisticsError.nonfinite_input):
        _ = one_sample_z_test(x, 1, inf[.float64]())
    x[0] = nan[.float64]()
    with assert_raises(error=StatisticsError.nonfinite_input):
        _ = one_sample_z_test[4](x, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
