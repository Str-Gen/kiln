from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import exp, inf, nan, log
from datastructures import logaddexp, logaddexp_many, SpecialFunctionError


def test_identity_and_limits() raises:
    var k = inf[.float64]()
    for x in [-k, Float64(-1e308), -7, 0, 2, Float64.max_finite, k]:
        assert_equal(logaddexp(-k, x), x)
        assert_equal(logaddexp(x, -k), x)
        assert_equal(logaddexp(x, k), k)
        assert_equal(logaddexp(k, x), k)
    assert_equal(
        logaddexp(Float64.max_finite, -Float64.max_finite), Float64.max_finite
    )
    assert_equal(logaddexp(700, 700), 700 + log(Float64(2)))
    assert_true(abs(logaddexp(0, -40) - exp(Float64(-40))) < 2e-33)
    assert_equal(logaddexp(-745, 0), Float64(5e-324))


def test_pairs_and_shape() raises:
    var x = List[Float64]()
    var y = List[Float64]()
    for i in range(257):
        x.append(Float64((43 * i) % 177 - 88) / 4)
        y.append(Float64((19 * i) % 121 - 60) / 8)
    comptime for w in [1, 2, 4, 8]:
        var a = logaddexp_many[w](x, y)
        var b = logaddexp_many[w](y, x)
        assert_equal(a, b)
        assert_equal(len(a), len(x))
        for i in range(len(x)):
            assert_true(abs(a[i] - log(exp(x[i]) + exp(y[i]))) < 5e-15)
        with assert_raises(error=SpecialFunctionError.length_mismatch()):
            _ = logaddexp_many[w](x, y[1:])
    x[9] = nan[.float64]()
    y[8] = nan[.float64]()
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(8)):
        _ = logaddexp_many[8](x, y)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
