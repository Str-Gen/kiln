from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan, inf
from datastructures import StatisticsError, absolute_gini, sample_absolute_gini


def test_pairwise_model() raises:
    var x: List[Float64] = [22, -22]
    for i in range(64):
        x.append(Float64((17 * i + 5) % 23 - 11))
        var total = Float64(0)
        var gap = Float64(0)
        for a in x:
            total += abs(a)
            for b in x:
                gap += abs(abs(a) - abs(b))
        var g = gap / (2 * total * Float64(len(x)))
        var copy = x.copy()
        comptime for w in [1, 2, 4, 8]:
            assert_true(abs(absolute_gini[w](x) - g) <= 1e-14)
            var adjusted = sample_absolute_gini[w](x)
            assert_true(
                abs(adjusted - g * Float64(len(x)) / Float64(len(x) - 1))
                <= 1e-14
            )
        assert_equal(x, copy)


def test_scales_and_duplicates() raises:
    var z: List[Float64] = [0, -0.0, 0, 0]
    assert_equal(absolute_gini(z), 0.0)
    assert_equal(sample_absolute_gini(z), 0.0)
    for scale in [Float64.max_finite, Float64(5e-324), Float64(31)]:
        var x: List[Float64] = [0, 0, -scale, 0]
        assert_equal(absolute_gini[4](x), 0.75)
        assert_equal(sample_absolute_gini[2](x), 1.0)
        x = [scale, -scale, scale, scale]
        assert_equal(absolute_gini(x), 0.0)


def test_errors() raises:
    var x: List[Float64] = [1]
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = absolute_gini(x)
    x.append(nan[.float64]())
    with assert_raises(error=StatisticsError.nonfinite_input):
        _ = sample_absolute_gini[2](x)
    x[1] = inf[.float64]()
    with assert_raises(error=StatisticsError.nonfinite_input):
        _ = absolute_gini[8](x)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
