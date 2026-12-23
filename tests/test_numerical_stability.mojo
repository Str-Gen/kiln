"""Exact integer sums, extreme scales and analytic derivatives."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.memory import bitcast
from std.math import sqrt, hypot, log, exp, nan, inf, isfinite
from datastructures import (
    central_difference,
    scaled_norm,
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


def test_scaled_norm_triples() raises:
    for s in [
        Float64(1),
        Float64(1e-300),
        Float64(1e300),
        Float64(1e-170),
        Float64(1e170),
    ]:
        var data: List[Float64] = [
            nan[.float64](),
            3 * s,
            -4 * s,
            0,
            inf[.float64](),
        ]
        var norm = scaled_norm(data[1:4])
        assert_true(abs(norm / s - 5) < 2e-15)
        assert_true(abs(scaled_norm[1](data[1:4]) / s - 7) < 2e-15)
        assert_true(abs(norm / hypot(data[1], data[2]) - 1) < 1e-15)
    var tiny = bitcast[.float64](Int64(1))
    var v: List[Float64] = [3 * tiny, 4 * tiny]
    assert_equal(scaled_norm(v), 5 * tiny)
    var zeros = List[Float64]()
    assert_equal(scaled_norm(zeros), Float64(0))
    zeros.append(-0.0)
    assert_equal(scaled_norm[1](zeros), Float64(0))


def test_scaled_norm_reductions() raises:
    for n in [1, 2, 17, 257, 4097]:
        var v = List[Float64]()
        var l1 = 0
        var squares = 0
        var model = Float64(0)
        for i in range(n):
            var a = (i * 17) % 53 - 26
            v.append(Float64(a))
            l1 += abs(a)
            squares += a * a
            model = hypot(model, Float64(a))
        var norm = scaled_norm(v)
        assert_true(abs(norm / sqrt(Float64(squares)) - 1) < 1e-15)
        assert_true(abs(norm / model - 1) < 1e-13)
        assert_true(abs(scaled_norm[1](v) / Float64(l1) - 1) < 1e-15)
    var bad: List[Float64] = [1.7e308, 1.7e308]
    comptime for p in [1, 2]:
        with assert_raises(error=NumericError.overflow):
            _ = scaled_norm[p](bad)
    for x in [inf[.float64](), nan[.float64]()]:
        bad[1] = x
        with assert_raises(error=NumericError.nonfinite):
            _ = scaled_norm(bad)


def _cubic(x: Float64) -> Float64:
    return x * x * x - 2 * x + 1


def test_central_analytic_and_steps() raises:
    for i in range(-128, 129):
        var x = Float64(i) / 16
        var d = central_difference(_cubic, x)
        assert_equal(d.evaluations, 4)
        assert_true(d.step > 0 and d.error >= 0)
        var exact = 3 * x * x - 2
        assert_true(abs(d.value - exact) < 2e-8)
        var e = central_difference(lambda t: exp(t), x)
        assert_true(abs(e.value / exp(x) - 1) < 2e-9)
    var errors = List[Float64]()
    for h in [Float64(0.125), Float64(0.03125), Float64(0.0078125)]:
        var d = central_difference(_cubic, 1, step=h)
        errors.append(abs(d.value - 1))
        assert_true(abs(d.error - h * h) < 1e-13)
    assert_equal(errors[0], 16 * errors[1])
    assert_equal(errors[1], 16 * errors[2])
    var near = central_difference(lambda t: Float64(1e12) + t, 1, step=1e-6)
    assert_equal(near.value, Float64(0))
    assert_true(near.error > 1)
    var wide = central_difference(lambda t: Float64(1e12) + t, 1, step=0.25)
    assert_equal(wide.value, Float64(1))
    var boundary = central_difference(lambda t: sqrt(t), 1e-8, step=1e-12)
    assert_true(abs(boundary.value / 5000 - 1) < 1e-8)


def test_central_limits_and_cap() raises:
    var calls = 0

    def counted(t: Float64) {mut calls} -> Float64:
        calls += 1
        return sqrt(t)

    for cap in range(-1, 4):
        with assert_raises(error=NumericError.evaluation_limit):
            _ = central_difference(counted, 1, max_evaluations=cap)
    for h in [
        Float64(-1),
        inf[.float64](),
        nan[.float64](),
        Float64(1e-30),
        Float64(1e308),
    ]:
        with assert_raises(error=NumericError.invalid_step):
            _ = central_difference(counted, 1, step=h)
    with assert_raises(error=NumericError.nonfinite):
        _ = central_difference(counted, inf[.float64]())
    assert_equal(calls, 0)
    with assert_raises(error=NumericError.nonfinite_sample):
        _ = central_difference(counted, 1e-8)
    assert_equal(calls, 2)
    var d = central_difference(counted, 1, max_evaluations=4)
    assert_equal(calls, 6)
    assert_true(abs(d.value - 0.5) < 1e-10)
    with assert_raises(error=NumericError.overflow):
        _ = central_difference(
            lambda t: Float64(1.7e308) if t > 0 else Float64(-1.7e308), 0
        )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
