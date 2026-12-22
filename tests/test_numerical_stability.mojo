"""Exact integer sums, extreme scales and analytic derivatives."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import log, exp, nan, inf, isfinite
from datastructures import (
    softmax,
    log_sum_exp,
    CompensatedSum,
    NumericError,
)


def test_severe_cancellation() raises:
    for size in [1, 2, 7, 17, 257, 4097]:
        var values = List[Float64]()
        var expected = 0
        for i in range(size):
            var v = (i * 17) % 19 - 8
            values.append(Float64(1 << 58))
            values.append(Float64(v) / 16)
            values.append(-Float64(1 << 58))
            expected += v
        var a = CompensatedSum()
        assert_equal(a.value(), Float64(0))
        for x in values:
            a.add(x)
        assert_equal(a.value(), Float64(expected) / 16)
        for width in [1, 2, 3, 7, 32, 127]:
            var merged = CompensatedSum()
            for start in range(0, len(values), width):
                var part = CompensatedSum()
                for j in range(start, min(start + width, len(values))):
                    part.add(values[j])
                var saved = part.value()
                merged.merge(part)
                assert_equal(part.value(), saved)
            assert_equal(merged.value(), a.value())
        a.reset()
        assert_equal(a.value(), Float64(0))


def test_sum_merge_preserves_hidden_correction() raises:
    var a = CompensatedSum()
    var b = CompensatedSum()
    a.add(-1e100)
    b.add(1e100)
    b.add(1)
    a.merge(b)
    assert_equal(a.value(), Float64(1))
    for x in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=NumericError.nonfinite):
            a.add(x)
        assert_equal(a.value(), Float64(1))
    a.add(1.7e308)
    var copy = a.copy()
    with assert_raises(error=NumericError.overflow):
        a.merge(copy)
    assert_equal(a.value(), copy.value())
    a.add(-1.7e308)
    assert_equal(a.value(), Float64(1))


def test_exponential_normalization() raises:
    for n in [1, 2, 3, 7, 17, 257, 4097]:
        var x = List[Float64]()
        var expected = Float64(0)
        for i in range(n):
            var v = Float64((17 * i) % 21 - 10)
            x.append(v)
            expected += exp(v)
        var base = log_sum_exp(x)
        assert_true(abs(base - log(expected)) < 2e-13)
        var weights = softmax(x)
        var total = Float64(0)
        for i in range(n):
            total += weights[i]
            assert_true(abs(weights[i] - exp(x[i]) / expected) < 1e-13)
            x[i] += 10000
        assert_true(abs(total - 1) < 2e-13)
        assert_true(abs((log_sum_exp(x) - 10000) - base) < 2e-12)
        assert_equal(weights, softmax(x))
    var equal = List[Float64](length=17, fill=-1e300)
    for w in softmax(equal):
        assert_equal(w, Float64(1) / 17)
    var tail: List[Float64] = [0, -50]
    assert_true(abs(log_sum_exp(tail) / exp(Float64(-50)) - 1) < 1e-14)
    var extreme: List[Float64] = [-1.7e308, 1.7e308]
    assert_equal(log_sum_exp(extreme), extreme[1])
    var probs = softmax(extreme)
    assert_equal(probs[0], Float64(0))
    assert_equal(probs[1], Float64(1))


def test_exponential_nonfinite_policy() raises:
    var pinf = inf[.float64]()
    var x = List[Float64]()
    assert_equal(log_sum_exp(x), -pinf)
    with assert_raises(error=NumericError.zero_mass):
        _ = softmax(x)
    x.append(-pinf)
    assert_equal(log_sum_exp(x), -pinf)
    with assert_raises(error=NumericError.zero_mass):
        _ = softmax(x)
    x.append(1)
    assert_equal(log_sum_exp(x), Float64(1))
    assert_equal(softmax(x)[0], Float64(0))
    x.append(pinf)
    x.append(pinf)
    assert_equal(log_sum_exp(x), pinf)
    var refp: List[Float64] = [0, 0, 0.5, 0.5]
    assert_equal(softmax(x), refp)
    x.append(nan[.float64]())
    with assert_raises(error=NumericError.nonfinite):
        _ = softmax(x)
    with assert_raises(error=NumericError.nonfinite):
        _ = log_sum_exp(x)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
