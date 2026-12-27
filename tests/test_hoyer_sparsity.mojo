from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan, sqrt
from datastructures import StatisticsError, hoyer_sparsity


def test_scaled_endpoints() raises:
    for s in [Float64.max_finite, Float64(5e-324), Float64(7)]:
        var x: List[Float64] = [0, 0, -s, 0]
        assert_equal(hoyer_sparsity[4](x), 1.0)
        x = [s, s, -s, s, -s, s, -s]
        assert_true(abs(hoyer_sparsity[2](x)) < 2e-15)
        x = [s, s, 0, 0]
        assert_true(abs(hoyer_sparsity(x) - (2 - sqrt(Float64(2)))) < 1e-15)


def test_norms() raises:
    var x: List[Float64] = [1]
    var a = Float64(1)
    var b = Float64(1)
    for i in range(128):
        var v = Float64((71 * i + 37) % 127 - 63)
        x.append(v)
        a += abs(v)
        b += v * v
        var root = sqrt(Float64(len(x)))
        var answer = (root - a / sqrt(b)) / (root - 1)
        comptime for w in [1, 2, 4, 8]:
            assert_true(abs(hoyer_sparsity[w](x) - answer) < 1e-14)


def test_invalid() raises:
    var x: List[Float64] = [0]
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = hoyer_sparsity(x)
    x.append(0)
    with assert_raises(error=StatisticsError.zero_power):
        _ = hoyer_sparsity(x)
    x.append(nan[.float64]())
    with assert_raises(error=StatisticsError.nonfinite_input):
        _ = hoyer_sparsity[2](x)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
