"""Exact harmonics, energy, periodic continuations and arbitrary-length transforms."""
from std.math import sin, cos, tau, pi, nan, inf
from std.memory import bitcast
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import CardinalTrigonometric, InterpolationError


def close(x: Float64, y: Float64) raises:
    assert_true(abs(x - y) < 5e-11 * max(Float64(1), abs(y)))


def test_period_mean_and_harmonics() raises:
    for n in [5, 6, 7, 8, 11, 16, 25, 32, 63, 64, 127, 128, 257]:
        var data = List[Float64]()
        for j in range(n):
            var a = Float64(tau) * Float64(j) / Float64(n)
            data.append(2 + 3 * cos(a) - 4 * sin(2 * a))
        var T = Float64(n) / 4
        var f = Float64(tau) / T
        comptime for w in [1, 2, 4, 8]:
            var wave = CardinalTrigonometric[w](data, -3.0, 0.25)
            assert_equal(len(wave), n)
            assert_equal(wave.period(), T)
            close(wave.integral(), 2 * T)
            close(wave.squared_l2(), 16.5 * T)
            for i in range(-41, 142):
                var t = Float64(i) / 32 * T
                var a = f * t
                close(wave.value(t - 3), 2 + 3 * cos(a) - 4 * sin(2 * a))
                close(
                    wave.derivative(t - 3), -f * (3 * sin(a) + 8 * cos(2 * a))
                )
                close(
                    wave.derivative[2](t - 3),
                    f * f * (-3 * cos(a) + 16 * sin(2 * a)),
                )


def test_nyquist_and_constant() raises:
    for n in [2, 4, 6, 10, 16, 19 * 2, 64]:
        var data = List[Float64]()
        for i in range(n):
            data.append(2.0 if i % 2 == 0 else -2.0)
        var wave = CardinalTrigonometric(data, 1.0, 1.0)
        close(wave.squared_l2(), 2 * Float64(n))
        close(wave.integral(), 0.0)
        for i in range(-19, 21):
            var t = Float64(i) / 8
            close(wave.value(1 + t), 2 * cos(Float64(pi) * t))
            close(
                wave.derivative(1 + t), -2 * Float64(pi) * sin(Float64(pi) * t)
            )
            close(
                wave.derivative[2](1 + t),
                -2 * Float64(pi * pi) * cos(Float64(pi) * t),
            )
    for n in [1, 2, 3, 7, 16]:
        var data = List[Float64](length=n, fill=-3.0)
        var c = CardinalTrigonometric(data, 0.0, 0.125)
        assert_equal(c.value(1e230), -3.0)
        assert_equal(c.derivative(-10.0), 0.0)
        assert_equal(c.derivative[2](0.0), 0.0)
        assert_equal(c.integral(), -3 * c.period())
        assert_equal(c.squared_l2(), 9 * c.period())


def test_independent_cardinal_kernel() raises:
    # Dirichlet interpolation, with half weight at the Nyquist endpoint.
    for n in [3, 4, 5, 7, 8, 13, 16, 27, 64, 101]:
        var data = List[Float64]()
        for i in range(n):
            data.append(Float64((i * i + 17 * i + 5) % 29) - 7)
        var wave = CardinalTrigonometric(data, 0.5, 0.5)
        for i in range(41):
            var u = Float64(i * n) / 41 + 0.125
            var expected = Float64(0)
            for j in range(n):
                var x = Float64(pi) * (u - Float64(j)) / Float64(n)
                var factor = cos(x) if n % 2 == 0 else Float64(1)
                expected += (
                    data[j]
                    * factor
                    * sin(Float64(n) * x)
                    / (Float64(n) * sin(x))
                )
            close(wave.value(0.5 + u / 2), expected)


def test_exact_knots_and_owned_data() raises:
    var data: List[Float64] = [-0.0, 0.0, 1.5, 5.25, -3.0, 1.0, 8.0]
    var wave = CardinalTrigonometric(data, 1.7, 0.1)
    var saved = wave.copy()
    for i in range(len(data)):
        var knot = Float64(i).fma(0.1, 1.7)
        assert_equal(
            bitcast[.uint64](saved.value(knot)), bitcast[.uint64](data[i])
        )
    data.clear()
    assert_equal(saved.value(1.7), 0.0)
    close(wave.value(3.21), saved.value(3.21 - 7 * wave.period()))


def test_batched_derivatives_and_seam() raises:
    var data: List[Float64] = [1.0, 0.0, -1.0, 0.0]
    var wave = CardinalTrigonometric(data, 0.0, 0.25)
    var queries: List[Float64] = [nan[.float64]()]
    for i in range(139):
        queries.append(Float64(i - 64) / 32)
    for n in [0, 1, 3, 4, 5, 7, 8, 9, 16, 139]:
        var t = Span(queries)[1 : 1 + n]
        comptime for w in [1, 2, 4, 8]:
            var a = wave.values[w](t)
            var b = wave.derivatives[1, w](t)
            var c = wave.derivatives[2, w](t)
            assert_equal(len(a), n)
            assert_equal(len(b), n)
            assert_equal(len(c), n)
            for i in range(n):
                close(a[i], wave.value(t[i]))
                close(b[i], wave.derivative(t[i]))
                close(c[i], wave.derivative[2](t[i]))
    close(wave.value(1e200), 1.0)
    close(wave.value(-1e200), 1.0)


def test_scale_extremes() raises:
    var high: List[Float64] = [1e300, 0.0, -1e300, 0.0]
    var wide = CardinalTrigonometric(high, 0.0, 1e200)
    close(wide.derivative(1e200) / 1e100, -Float64(tau) / 4)
    close(wide.derivative[2](0.0) * 1e100, -Float64(tau * tau) / 16)
    with assert_raises(error=InterpolationError.arithmetic_failure):
        _ = wide.squared_l2()
    var tiny: List[Float64] = [1e-300, 0.0, -1e-300, 0.0]
    var narrow = CardinalTrigonometric(tiny, 0.0, 1e-200)
    close(narrow.derivative(1e-200) * 1e100, -Float64(tau) / 4)
    close(narrow.derivative[2](0.0) / 1e100, -Float64(tau * tau) / 16)
    var constant: List[Float64] = [1e200, 1e200]
    var large = CardinalTrigonometric(constant, 0.0, 5e-201)
    close(large.integral(), 1.0)
    close(large.squared_l2() / 1e200, 1.0)


def test_argument_checks() raises:
    var data = List[Float64]()
    with assert_raises(error=InterpolationError.invalid_shape):
        _ = CardinalTrigonometric(data, 0.0, 1.0)
    data.append(1)
    data.append(2)
    for h in [
        Float64(0),
        Float64(-1),
        nan[.float64](),
        inf[.float64](),
        Float64(1e308),
    ]:
        with assert_raises(error=InterpolationError.invalid_axis):
            _ = CardinalTrigonometric(data, 0.0, h)
    with assert_raises(error=InterpolationError.invalid_axis):
        _ = CardinalTrigonometric(data, 1e300, 1.0)
    var c = CardinalTrigonometric(data, 0.0, 1.0)
    for z in [inf[.float64](), -inf[.float64](), nan[.float64]()]:
        data[1] = z
        with assert_raises(error=InterpolationError.nonfinite_data):
            _ = CardinalTrigonometric(data, 0.0, 1.0)
        with assert_raises(error=InterpolationError.nonfinite_argument):
            _ = c.value(z)
        var t: List[Float64] = [0.0, 0.5, 1.0, z]
        with assert_raises(error=InterpolationError.nonfinite_argument):
            _ = c.derivatives[2, 4](t)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
