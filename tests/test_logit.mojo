from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import inf, nan, nextafter
from datastructures import (
    logit,
    logit_many,
    logistic_sigmoid,
    SpecialFunctionError,
)


def test_near_half_and_boundaries() raises:
    assert_equal(logit(0), -inf[.float64]())
    assert_equal(logit(1), inf[.float64]())
    assert_equal(logit(0.5), 0.0)
    var lo = nextafter(Float64(0.5), Float64(0))
    var hi = nextafter(Float64(0.5), Float64(1))
    assert_true(abs(logit(lo) + 2.220446049250313e-16) < 1e-31)
    assert_true(abs(logit(hi) - 4.440892098500626e-16) < 2e-31)
    assert_true(abs(logit(Float64(5e-324)) + 744.4400719213812) < 2e-13)
    assert_true(
        abs(logit(nextafter(Float64(1), Float64(0))) - 36.7368005696771) < 2e-14
    )


def test_round_trip() raises:
    var p = List[Float64]()
    for i in range(1, 1024):
        p.append(Float64(i) / 1024)
    comptime for w in [1, 2, 4, 8]:
        var values = logit_many[w](p)
        for i in range(len(p)):
            assert_true(abs(logistic_sigmoid(values[i]) - p[i]) < 3e-16)
            assert_true(abs(values[i] + values[len(p) - 1 - i]) < 3e-15)


def test_first_failure() raises:
    var p: List[Float64] = [1, 0, 0.5, -1e-300, 2, nan[.float64]()]
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=SpecialFunctionError.domain(3)):
            _ = logit_many[w](p)
        with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
            _ = logit_many[w](p[5:])
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = logit(nextafter(Float64(1), Float64(2)))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
