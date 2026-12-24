from std.collections import ImmSpan
from std.math import nan, inf
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import LanczosDerivative, LanczosError
from datastructures import PlainSeries, CompensatedSeries


def _close(x: Float64, y: Float64, eps: Float64 = 2e-9) raises:
    assert_true(abs(x - y) <= eps * (1 + abs(y)))


def _pow(x: Float64, p: Int) -> Float64:
    var y = Float64(1)
    for _ in range(p):
        y *= x
    return y


def test_polynomial_moments_and_endpoints() raises:
    for r in [1, 2, 3, 4, 5, 9, 18, 67]:
        for p in range(2, min(8, 2 * r) + 1):
            var h = Float64(1) / Float64(r)
            var d = LanczosDerivative[1](h, r, p)
            var a = LanczosDerivative[2](h, r, p)
            assert_equal(len(d), 2 * r + 1)
            for k in range(p + 1):
                var data = List[Float64]()
                for j in range(-r, r + 1):
                    data.append(_pow(Float64(j) * h, k))
                var y = d.apply[8](data)
                var z = a.apply[4](data)
                assert_equal(len(y), len(data))
                for i in range(len(data)):
                    var x = Float64(i - r) * h
                    _close(y[i], Float64(k) * _pow(x, max(0, k - 1)))
                    _close(z[i], Float64(k * (k - 1)) * _pow(x, max(0, k - 2)))


def test_five_point_least_squares() raises:
    # Fit a quadratic at five equally spaced nodes using the
    # closed-form normal equations at the center.
    var d = LanczosDerivative[1](1, radius=2, degree=2)
    var a = LanczosDerivative[2](1, radius=2, degree=2)
    for i in range(5):
        var impulse = List[Float64](length=5, fill=0)
        impulse[i] = 1
        var p = Float64(i - 2)
        var v = p / 10
        var acc = (p * p - 2) / 7
        var slopes = d.apply[4](impulse)
        var curves = a.apply[4](impulse)
        for j in range(5):
            _close(slopes[j], v + acc * Float64(j - 2), 1e-14)
            _close(curves[j], acc, 1e-14)


def _check[
    order: Int
](filter: LanczosDerivative[order], a: ImmSpan[Float64, _]) raises:
    var values = filter.apply(a)
    for i in range(len(a)):
        assert_equal(filter.at(a, i), values[i])
    comptime for width in [1, 2, 4, 8]:
        var b = filter.apply[width, CompensatedSeries](a)
        var c = filter.apply[width, PlainSeries](a)
        assert_equal(b, values)
        for i in range(len(a)):
            _close(c[i], values[i], 1e-12)


def test_offsets_lanes_tails_and_copy() raises:
    var x = List[Float64]()
    var seed = UInt64(20261224)
    for _ in range(170):
        seed = seed * 6364136223846793005 + 1442695040888963407
        x.append(Float64(seed >> 40) / 16777216.0 - 0.5)
    for r in [2, 3, 9, 18]:
        var d = LanczosDerivative[1](0.125, r, 3)
        var a = LanczosDerivative[2](0.125, r, 3)
        var copied = d.copy()
        for i in range(16):
            var s = Span(x)[i : i + 2 * r + 1 + 3 * i]
            _check(copied, s)
            _check(a, s)
            assert_equal(d.apply(s), copied.apply(s))


def test_constant_offset_and_noise() raises:
    var flat = List[Float64](length=131, fill=1e300)
    var d = LanczosDerivative[1](0.125)
    var a = LanczosDerivative[2](0.125)
    var zero = List[Float64](length=131, fill=0)
    assert_equal(d.apply[4](flat), zero)
    assert_equal(a.apply[8](flat), zero)
    var data = List[Float64]()
    for i in range(131):
        data.append(Float64(i) / 8 + (0.25 if i % 2 else -0.25))
    var result = d.apply[4](data)
    for i in range(18, 113):
        _close(result[i], 1, 1e-13)
    # A single-step forward difference on this noise alternates -3 and 5.
    for i in range(130):
        assert_true(abs((data[i + 1] - data[i]) * 8 - 1) >= 4)


def test_invalid_configuration() raises:
    comptime E = LanczosError
    with assert_raises(error=E.invalid_radius()):
        _ = LanczosDerivative[1](1, 0, 2)
    with assert_raises(error=E.invalid_radius()):
        _ = LanczosDerivative[2](1, Int.max, 2)
    with assert_raises(error=E.invalid_degree()):
        _ = LanczosDerivative[2](1, 5, 1)
    with assert_raises(error=E.invalid_degree()):
        _ = LanczosDerivative[1](1, 2, 5)
    with assert_raises(error=E.invalid_degree()):
        _ = LanczosDerivative[1](1, 8, 9)
    for spacing in [
        Float64(0),
        Float64(-2),
        inf[DType.float64](),
        nan[DType.float64](),
    ]:
        with assert_raises(error=E.invalid_spacing()):
            _ = LanczosDerivative[1](spacing)
    with assert_raises(error=E.invalid_spacing()):
        _ = LanczosDerivative[2](1e-200)
    with assert_raises(error=E.invalid_spacing()):
        _ = LanczosDerivative[2](1e220)


def test_invalid_input_and_window_scope() raises:
    comptime E = LanczosError
    var d = LanczosDerivative[1](1.0, 2, 2)
    var data = List[Float64](length=12, fill=1)
    for n in range(5):
        with assert_raises(error=E.insufficient_samples()):
            _ = d.apply[4](Span(data)[:n])
    with assert_raises(error=E.out_of_bounds(-1)):
        _ = d.at(data, -1)
    with assert_raises(error=E.out_of_bounds(12)):
        _ = d.at(data, 12)
    data[8] = nan[DType.float64]()
    data[6] = inf[DType.float64]()
    with assert_raises(error=E.nonfinite_sample(6)):
        _ = d.apply[8](data)
    with assert_raises(error=E.nonfinite_sample(8)):
        _ = d.at(data, 11)
    assert_equal(d.at(data, 0), 0.0)
    data[6] = 0
    data[8] = 0
    data[7] = 1e308
    data[9] = -1e308
    with assert_raises(error=E.nonfinite_result()):
        _ = d.apply[4](data)


def test_noisy_quadratic_reduces_derivative_error() raises:
    var input = List[Float64]()
    var seed = UInt64(20261224)
    for i in range(513):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var x = Float64(i - 256) / 16
        var noise = (Float64(seed >> 40) / 16777216.0 - 0.5) / 4
        input.append((x - 1) * x + noise)
    var v = LanczosDerivative[1](0.0625, 9, 3).apply[4](input)
    var a = LanczosDerivative[2](0.0625, 9, 3).apply[4](input)
    var sv = Float64(0)
    var sa = Float64(0)
    var rv = Float64(0)
    var ra = Float64(0)
    for i in range(1, len(input) - 1):
        var speed = 2 * Float64(i - 256) / 16 - 1
        var dv = (input[i + 1] - input[i - 1]) * 8
        var da = (input[i + 1] - 2 * input[i] + input[i - 1]) * 256
        sv += (v[i] - speed) * (v[i] - speed)
        sa += (a[i] - 2) * (a[i] - 2)
        rv += (dv - speed) * (dv - speed)
        ra += (da - 2) * (da - 2)
    assert_true(sv * 10 < rv)
    assert_true(sa * 10 < ra)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
