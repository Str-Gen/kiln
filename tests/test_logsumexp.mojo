from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import log, exp, inf, nan
from datastructures import logsumexp, logaddexp, SpecialFunctionError


def test_empty_and_absorbing() raises:
    var k = inf[.float64]()
    var x = List[Float64]()
    assert_equal(logsumexp(x), -k)
    x = [-k, -k]
    assert_equal(logsumexp[8](x), -k)
    x.append(30)
    assert_equal(logsumexp[4](x), 30.0)
    x.append(k)
    x.append(k)
    assert_equal(logsumexp[4](x), k)
    x.append(nan[.float64]())
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=SpecialFunctionError.nonfinite_argument(5)):
            _ = logsumexp[w](x)


def test_shift_and_ties() raises:
    var x = List[Float64]()
    var shifted = List[Float64]()
    var total = Float64(0)
    for i in range(129):
        var v = Float64(i % 13 - 6) / 2
        total += exp(v)
        x.append(v)
        shifted.append(v - 1200)
        comptime for w in [1, 2, 4, 8]:
            assert_true(abs(logsumexp[w](x) - log(total)) < 5e-15)
            assert_true(abs(logsumexp[w](shifted) + 1200 - log(total)) < 2e-13)
    x = [1000, 1000, 1000, 1000]
    assert_equal(logsumexp[4](x), 1000 + log(Float64(4)))


def test_dominated_residual() raises:
    var x: List[Float64] = [0, -60]
    assert_equal(logsumexp[2](x), logaddexp(0, -60))
    x = List[Float64](length=4097, fill=-748)
    x[7] = 0
    # The tail sum survives even when each individual term rounds to zero.
    comptime for w in [1, 2, 4, 8]:
        var v = logsumexp[w](x)
        assert_equal(v, Float64(5.73e-322))
    x[7] = Float64.max_finite
    assert_equal(logsumexp[8](x), Float64.max_finite)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
