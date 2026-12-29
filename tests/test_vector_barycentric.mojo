"""Shared Floater-Hormann weights and analytic vector derivatives."""

from std.collections import Array
from std.math import inf, nan, nextafter
from std.memory import bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    BarycentricRational,
    CurvePoints,
    InterpolationError as Failure,
    VectorBarycentricRational as Curve,
)


comptime P = Array[Float64, 2]


@fieldwise_init
struct Parabola(CurvePoints):
    comptime dimension = 2
    var count: Int

    def __len__(self) -> Int:
        return self.count

    def point(self, i: Int) -> P:
        var x = Float64(i) / 4
        return [2 * x - 3, x * x + 1]


def near(a: Float64, b: Float64) raises:
    assert_true(abs(a - b) <= 1e-10 * max(Float64(1), abs(b)))


def _check_scalar[dim: Int]() raises:
    comptime Point = Array[Float64, dim]
    for n in [2, 4, 8, 17, 65]:
        var x = List[Float64]()
        var y = List[Point]()
        for i in range(n):
            x.append(Float64(3 * i + i % 2) / 4 - 2)
            var p = Point(fill=0)
            for k in range(dim):
                p[k] = Float64(((i + 19) * (k + 3) * 17) % 83 - 41) / 8
            y.append(p^)
        for d in range(min(n, 7)):
            var curve = Curve[dim](x, y, d)
            assert_equal(len(curve), n)
            for k in range(dim):
                var v = List[Float64]()
                for i in range(n):
                    v.append(y[i][k])
                var scalar = BarycentricRational(x, v, d)
                for i in range(n):
                    assert_equal(curve.value(x[i])[k], y[i][k])
                    if i:
                        for t in [
                            x[i] - 0.125,
                            (x[i] + x[i - 1]) / 2,
                            nextafter(x[i], x[i - 1]),
                        ]:
                            near(curve.value(t)[k], scalar.value(t))


def test_one_scalar_per_coordinate() raises:
    comptime for dim in [1, 2, 3, 5]:
        _check_scalar[dim]()


def test_polynomial_tangents() raises:
    var t = List[Float64]()
    for i in range(13):
        t.append(Float64(i) / 4)
    for d in [2, 3, 4, 7, 12]:
        var f = Curve[2](t, Parabola(len(t)), d)
        for i in range(97):
            var x = Float64(i) / 32
            var point = f.value(x)
            near(point[0], 2 * x - 3)
            near(point[1], x * x + 1)
            for u in [x, nextafter(x, 0), nextafter(x, 3)]:
                var tangent = f.tangent(u)
                near(tangent[0], 2)
                near(tangent[1], 2 * u)


def test_rational_tangent_and_singleton() raises:
    var x: List[Float64] = [0, 1, 2]
    var y: List[P] = [[0, 5], [1, 5], [0, 5]]
    var f = Curve[2](x, y, 0)
    for i in range(129):
        var t = Float64(i) / 64
        var u = t - 1
        var denom = 1 + u * u
        near(f.value(t)[0], (1 - u * u) / denom)
        near(f.tangent(t)[0], -4 * u / (denom * denom))
        assert_equal(f.tangent(t)[1], 0)
    var z = Curve[2](x[1:2], y[1:2], 0)
    assert_equal(z.value(1), y[1])
    assert_equal(z.tangent(1), P(fill=0))


def _make() raises -> Curve[2]:
    var x: List[Float64] = [-1, 0, 1, 2, 3, 4]
    var y: List[P] = [[-1, 0], [0, -0.0], [1, 1], [2, 4], [3, 9], [4, 16]]
    var f = Curve[2](x[1:5], y[1:5], 2)
    x.clear()
    y[2][1] = 99
    y.clear()
    return f^


def test_owned_input_and_output() raises:
    var f = _make()
    var c = f.copy()
    var p = f.value(1)
    p[0] = 42
    assert_equal(c.value(1)[1], 1)
    assert_equal(f.value(1)[0], 1)
    assert_equal(
        bitcast[.uint64](c.value(0)[1]), bitcast[.uint64](Float64(-0.0))
    )
    near(f.tangent(1.125)[1], 2.25)


def test_scaled_derivative_and_overflow() raises:
    var tiny = bitcast[.float64](UInt64(1))
    for h in [tiny * 4, Float64(1e-250), Float64(1e250)]:
        var x: List[Float64] = [0, h, 2 * h, 3 * h]
        var y: List[P] = [[0, 0], [h, -h], [2 * h, -2 * h], [3 * h, -3 * h]]
        var f = Curve[2](x, y, 3)
        for i in range(13):
            var t = Float64(i) / 4
            var a = f.tangent(t * h)
            near(a[0], 1)
            near(a[1], -1)
            near(f.value(t * h)[0] / h, t)
    var x: List[Float64] = [0, 1]
    var y: List[P] = [[0, 0], [1e300, 1]]
    var f = Curve[2](x, y, 1)
    near(f.value(tiny)[0] / (tiny * 1e300), 1)
    near(f.tangent(tiny)[0] / 1e300, 1)
    var top = Float64.max_finite
    var ends: List[P] = [[-top, top], [top, top]]
    var line = Curve[2](x, ends, 1)
    assert_equal(line.value(0.5)[0], 0)
    assert_equal(line.value(0.5)[1], top)
    with assert_raises(error=Failure.arithmetic_failure):
        _ = line.tangent(0)
    var big: List[Float64] = [0, top]
    var smooth = Curve[2](big, ends, 1)
    near(smooth.tangent(0)[0], 2)
    near(smooth.tangent(top / 2)[0], 2)
    near(smooth.tangent(top)[0], 2)


def test_domains_and_cancellation() raises:
    var x: List[Float64] = [0, 1, 2]
    var y: List[P] = [[0, 0], [1, 1], [2, 4]]
    with assert_raises(error=Failure.invalid_shape):
        _ = Curve[2](x[:0], y[:0], 0)
    with assert_raises(error=Failure.invalid_shape):
        _ = Curve[2](x, Parabola(2), 1)
    for d in [-1, 3, Int.max]:
        with assert_raises(error=Failure.invalid_degree):
            _ = Curve[2](x, y, d)
    var f = Curve[2](x, y, 2)
    for t in [-1.0, 2.1]:
        with assert_raises(error=Failure.out_of_domain):
            _ = f.tangent(t)
    for t in [nan[.float64](), inf[.float64]()]:
        with assert_raises(error=Failure.nonfinite_argument):
            _ = f.value(t)
        y[1][1] = t
        with assert_raises(error=Failure.nonfinite_data):
            _ = Curve[2](x, y, 1)
        y[1][1] = 1
    x[1] = 0
    with assert_raises(error=Failure.invalid_axis):
        _ = Curve[2](x, y, 1)
    x[1] = 1
    for i in range(3, 129):
        x.append(Float64(i))
        y.append(P(fill=Float64(i)))
    var bad = Curve[2](x, y, 128)
    with assert_raises(error=Failure.ill_conditioned):
        _ = bad.value(0.5)
    with assert_raises(error=Failure.ill_conditioned):
        _ = bad.tangent(0.5)
    assert_equal(bad.value(1), y[1])


def _lanes[dim: Int]() raises:
    comptime Point = Array[Float64, dim]
    var t = List[Float64]()
    var y = List[Point]()
    for i in range(35):
        t.append(Float64(3 * i + i % 2) / 4 - 2)
        var a = Point(fill=0)
        for k in range(dim):
            a[k] = Float64(((i + 19) * (k + 3) * 17) % 83 - 41) / 8
        y.append(a^)
    for d in [0, 1, 3, 6]:
        var f = Curve[dim](t[1:34], y[1:34], d)
        for i in range(1, 33):
            for x in [t[i], t[i] + 0.125, nextafter(t[i], t[i + 1])]:
                var v = f.value[1](x)
                var a = f.tangent[1](x)
                var vs = f._query[False, 1, True](x)
                var ds = f._query[True, 1, True](x)
                for k in range(dim):
                    near(v[k], vs[k])
                    near(a[k], ds[k])
                comptime for w in [1, 2, 4, 8, simd_width_of[Float64]()]:
                    assert_equal(v, f.value[w](x))
                    assert_equal(a, f.tangent[w](x))


def test_coordinate_widths() raises:
    _lanes[3]()
    _lanes[9]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
