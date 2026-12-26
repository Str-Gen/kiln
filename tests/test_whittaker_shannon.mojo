"""Finite sinc sums, analytic derivatives and rounded grid addresses."""
from std.math import sin, cos, pi, nan, inf
from std.memory import bitcast
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import WhittakerShannon, InterpolationError, PlainSeries


def close(got: Float64, want: Float64) raises:
    assert_true(abs(got - want) <= 2e-11 * max(Float64(1), abs(want)))


def test_one_sample_near_and_far() raises:
    var data: List[Float64] = [1.0]
    var pulse = WhittakerShannon(data, 0.0, 1.0)
    assert_equal(len(pulse), 1)
    assert_equal(pulse.value(0.0), 1.0)
    assert_equal(pulse.derivative(0.0), 0.0)
    for t in [Float64(1e-100), Float64(1e-18), Float64(1e-9), Float64(-1e-9)]:
        close(pulse.derivative(t) / t, -Float64(pi * pi) / 3)
        close(pulse.value(t), 1)
    for i in range(-75, 76):
        if i == 0:
            continue
        assert_equal(pulse.value(Float64(i)), 0.0)
        var s = Float64(1) if i % 2 == 0 else Float64(-1)
        close(pulse.derivative(Float64(i)), s / Float64(i))
    assert_equal(pulse.value(1e200), 0.0)
    close(pulse.derivative(1e200) * 1e200, 1.0)


def test_finite_superposition_and_derivative() raises:
    for count in [1, 2, 3, 7, 8, 13, 16, 19, 64, 117]:
        var y = List[Float64]()
        for j in range(count):
            y.append(Float64((j * j + 11 * j + 2) % 19) - 8)
        var f = WhittakerShannon(y, -2, 0.5)
        for i in range(-18, 137):
            var x = Float64(i) / 8 + 0.0625
            var value = Float64(0)
            var dp = Float64(0)
            for k in range(count):
                var z = x - Float64(k)
                var a = Float64(pi) * z
                var v = sin(a) / a
                value += y[k] * v
                dp += y[k] * (cos(a) - v) / z
            close(f.value(-2 + 0.5 * x), value)
            close(f.derivative(-2 + 0.5 * x), 2 * dp)


def test_cardinal_values_and_slopes() raises:
    var y: List[Float64] = [2.0, -0.0, -1.0, 3.0, 0.0, 5.0]
    var f = WhittakerShannon(y, 0.3, 0.1)
    for i in range(len(y)):
        var t = Float64(i).fma(0.1, 0.3)
        assert_equal(bitcast[.uint64](f.value(t)), bitcast[.uint64](y[i]))
        var slope = Float64(0)
        for j in range(len(y)):
            if j != i:
                var sign = Float64(1) if (i - j) % 2 == 0 else Float64(-1)
                slope += sign * y[j] / Float64(i - j)
        close(f.derivative(t), slope / 0.1)
    var saved = f.copy()
    y.clear()
    assert_equal(saved.value(0.3), 2.0)


def test_batched_odd_lengths_subspans() raises:
    var y: List[Float64] = [1.0, 2.0, 4.0, 8.0, 1.0, -4.0, -3.0, 0.5, 0.0]
    var f = WhittakerShannon(y, 0, 0.25)
    var t: List[Float64] = [nan[.float64]()]
    for i in range(147):
        t.append(Float64(i - 45) / 32)
    for x in [Float64(1e-12), Float64(-1e-12), Float64(1e80)]:
        t.append(x)
    for n in [0, 1, 3, 4, 5, 7, 8, 9, 16, 19, 150]:
        var q = Span(t)[1 : 1 + n]
        comptime for w in [1, 2, 4, 8]:
            var a = f.values[w](q)
            var b = f.derivatives[w](q)
            assert_equal(len(a), n)
            assert_equal(len(b), n)
            for i in range(n):
                close(a[i], f.value(q[i]))
                close(b[i], f.derivative(q[i]))


def test_extreme_amplitudes_and_steps() raises:
    for x in [Float64(1e-300), Float64(1e300)]:
        var data: List[Float64] = [x]
        var f = WhittakerShannon(data, 0, x)
        close(f.value(0.5 * x) / x, 2 / Float64(pi))
        close(f.derivative(x), -1)
    var big: List[Float64] = [1.6e308, -1.6e308]
    var g = WhittakerShannon(big, 0, 0.125)
    close(g.value(0.0625), 0.0)
    with assert_raises(error=InterpolationError.arithmetic_failure):
        _ = g.derivative(0)
    var tiny: List[Float64] = [1.0]
    var q = WhittakerShannon(tiny, 0, 1e-300)
    with assert_raises(error=InterpolationError.arithmetic_failure):
        _ = q.value(1e300)


def test_invalid_arguments() raises:
    var data = List[Float64]()
    with assert_raises(error=InterpolationError.invalid_shape):
        _ = WhittakerShannon(data, 0, 1)
    data.append(1)
    for z in [Float64(0), Float64(-1), nan[.float64](), inf[.float64]()]:
        with assert_raises(error=InterpolationError.invalid_axis):
            _ = WhittakerShannon(data, 0, z)
    with assert_raises(error=InterpolationError.invalid_axis):
        _ = WhittakerShannon(data, nan[.float64](), 1.0)
    var f = WhittakerShannon(data, 0, 1)
    data.append(1)
    with assert_raises(error=InterpolationError.invalid_axis):
        _ = WhittakerShannon(data, 1e300, 1)
    for z in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        data[1] = z
        with assert_raises(error=InterpolationError.nonfinite_data):
            _ = WhittakerShannon(data, 0, 1)
        with assert_raises(error=InterpolationError.nonfinite_argument):
            _ = f.derivative(z)
        var t: List[Float64] = [0.0, 1.0, z]
        with assert_raises(error=InterpolationError.nonfinite_argument):
            _ = f.values[4](t)


def test_plain_policy_and_offset_sample_span() raises:
    var raw: List[Float64] = [nan[.float64](), 0.25, -2.0, 0.0, 4.0, 3.25]
    var f = WhittakerShannon[PlainSeries](Span(raw)[1:], 0.5, 0.25)
    var g = WhittakerShannon(Span(raw)[1:], 0.5, 0.25)
    var queries: List[Float64] = [-1.0, -0.5, 0.125, 0.9, 1.0, 2.0, 2.1]
    var a = f.values[4](queries)
    var b = f.derivatives[4](queries)
    for i in range(len(queries)):
        close(a[i], g.value(queries[i]))
        close(b[i], g.derivative(queries[i]))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
