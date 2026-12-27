from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import inf, log10, sqrt
from datastructures import StatisticsError, m2m4_snr


def test_quadratic_and_linear() raises:
    # Symmetric pairs have variance 5 and fourth moment 41.
    var x: List[Float64] = [-1, 1, -3, 3]
    var u = sqrt((Float64(3) - 41.0 / 25) / 2)
    var target = u / (1 - u)
    comptime for w in [1, 2, 4, 8]:
        var v = m2m4_snr[w](x)
        assert_true(abs(v.ratio - target) < 1e-13)
        assert_true(abs(v.decibels - 10 * log10(target)) < 1e-13)
        # With kurtoses 1 and 5, K = 5 - 4u.
        assert_true(abs(m2m4_snr[w](x, 1, 5).ratio - 5.25) < 1e-13)
        # Both roots are feasible for two symmetric two-level sources.
        assert_true(abs(m2m4_snr[w](x, 1, 1).ratio - 4) < 1e-13)


def test_repeated_scaled_data() raises:
    var base: List[Float64] = [-1, 1, -3, 3]
    var r = m2m4_snr(base)
    for s in [Float64(1e280), Float64(1e-290), Float64(-2)]:
        var x = List[Float64]()
        for _ in range(17):
            for v in base:
                x.append(v * s)
        comptime for w in [1, 2, 4, 8]:
            assert_true(abs(m2m4_snr[w](x).ratio - r.ratio) < 1e-13)


def test_invalid_model() raises:
    var x: List[Float64] = [4, 4, 4]
    with assert_raises(error=StatisticsError.constant_sample):
        _ = m2m4_snr(x)
    x = [0, 0, 0, 0, 0, 0, 0, 0, 1]
    with assert_raises(error=StatisticsError.invalid_fit):
        _ = m2m4_snr(x)
    x = [1, 2, 3, 4, 5, 6]
    with assert_raises(error=StatisticsError.invalid_fit):
        _ = m2m4_snr(x, 3, 3)
    with assert_raises(error=StatisticsError.invalid_fit):
        _ = m2m4_snr(x, 0.5, 2)
    x[1] = inf[.float64]()
    with assert_raises(error=StatisticsError.nonfinite_input):
        _ = m2m4_snr[4](x)


def test_single_double_and_missing_roots() raises:
    # Population kurtosis is exactly two.
    var x: List[Float64] = [0, 0, -1, 1]
    assert_equal(m2m4_snr(x, 1, 1).ratio, 1.0)
    assert_equal(m2m4_snr(x, 2, 1).ratio, 0.5)
    with assert_raises(error=StatisticsError.invalid_fit):
        _ = m2m4_snr(x, 5, 4)
    x = [-1, 1, -1, 1]
    with assert_raises(error=StatisticsError.invalid_fit):
        _ = m2m4_snr(x)
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = m2m4_snr(x[:1])
    with assert_raises(error=StatisticsError.nonfinite_input):
        _ = m2m4_snr(x, inf[.float64](), 3)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
