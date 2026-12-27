from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import inf, nan
from datastructures import (
    SpecialFunctionError,
    logistic_sigmoid,
    logistic_sigmoid_many,
    logistic_sigmoid_prime,
    logistic_sigmoid_prime_many,
)


def test_symmetry_slope_and_tails() raises:
    var x: List[Float64] = [
        -inf[.float64](),
        -1000,
        -746,
        -745,
        -744,
        -720,
        -40,
        -0.0,
        0,
        40,
        720,
        744,
        745,
        746,
        1000,
        inf[.float64](),
    ]
    assert_equal(logistic_sigmoid(0), 0.5)
    assert_equal(logistic_sigmoid_prime(-0.0), 0.25)
    assert_equal(logistic_sigmoid(-745), Float64(5e-324))
    assert_equal(logistic_sigmoid(-746), 0.0)
    assert_equal(logistic_sigmoid(-720), Float64(2.0322308024e-313))
    assert_equal(logistic_sigmoid(40), 1.0)
    assert_true(logistic_sigmoid_prime(40) > 0)
    assert_equal(logistic_sigmoid_prime(inf[.float64]()), 0.0)
    for i in range(-99, 100):
        x.append(Float64(i) / 8)
    comptime for w in [1, 2, 4, 8]:
        var y = logistic_sigmoid_many[w](x)
        var d = logistic_sigmoid_prime_many[w](x)
        for i in range(len(x)):
            var q = logistic_sigmoid(-x[i])
            assert_true(abs(y[i] + q - 1) < 3e-16)
            assert_true(
                abs(d[i] - logistic_sigmoid_prime(-x[i])) <= 1e-14 * d[i]
            )
            assert_true(abs(d[i] - y[i] * q) <= 2e-15 * d[i])
    assert_equal(logistic_sigmoid(-inf[.float64]()), 0.0)
    assert_equal(logistic_sigmoid(inf[.float64]()), 1.0)


def test_differentiation() raises:
    for i in range(-64, 65):
        var x = Float64(i) / 8
        var h = Float64(1.0 / 65536)
        var numerical = (logistic_sigmoid(x + h) - logistic_sigmoid(x - h)) / (
            2 * h
        )
        assert_true(abs(logistic_sigmoid_prime(x) - numerical) < 2e-11)


def test_nan_indices() raises:
    var x: List[Float64] = [0, 1, 2, 3, 4, nan[.float64](), 6, 7, 8]
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=SpecialFunctionError.nonfinite_argument(5)):
            _ = logistic_sigmoid_many[w](x)
        with assert_raises(error=SpecialFunctionError.nonfinite_argument(5)):
            _ = logistic_sigmoid_prime_many[w](x)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
