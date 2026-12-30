"""Fractional positions on a directed shorter arc."""

from std.math import abs, pi, nan, inf, sin
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import SphericalPoint, SphericalError, GreatCircleArc
from spherical_model import site, near, chord, xyz, RAD


def test_cardinal_routes() raises:
    var a = SphericalPoint(170, 0)
    var b = SphericalPoint(-170, 0)
    var arc = GreatCircleArc(a, b)
    assert_true(arc.start() == a)
    assert_true(arc.end() == b)
    assert_true(arc.at(0) == a)
    assert_true(arc.at(1) == b)
    near(arc.angle(), 20 * RAD)
    near(arc.at(0.5).central_angle(SphericalPoint(-180, 0)), 0, 1e-15)
    var over = GreatCircleArc(SphericalPoint(10, 80), SphericalPoint(-170, 80))
    near(over.at(0.5).central_angle(SphericalPoint(0, 90)), 0, 1e-15)
    near(over.at(0.75).latitude(), 85)


def test_constant_and_invalid_paths() raises:
    var a = SphericalPoint(15, 35)
    var arc = GreatCircleArc(a, a)
    assert_equal(arc.angle(), 0.0)
    assert_true(arc.at(0.371) == a)
    with assert_raises(error=SphericalError.ambiguous):
        _ = GreatCircleArc(a, SphericalPoint(-165, -35))
    with assert_raises(error=SphericalError.ambiguous):
        _ = GreatCircleArc(SphericalPoint(70, 90), SphericalPoint(33, -90))
    for f in [Float64(-0.1), Float64(1.1), inf[.float64](), nan[.float64]()]:
        with assert_raises(error=SphericalError.fraction):
            _ = arc.at(f)
        var v: List[Float64] = [0, 0.5, f, 1, 0.75]
        with assert_raises(error=SphericalError.fraction):
            _ = arc.sample[4](v)
        v[2] = 0.5
        v[4] = f
        with assert_raises(error=SphericalError.fraction):
            _ = arc.sample[2](v)


def test_closer_than_one_ulp_from_antipode() raises:
    var a = SphericalPoint(1e-16, 0)
    var b = SphericalPoint(-180, 0)
    var p = GreatCircleArc(a, b).at(0.5)
    near(p.longitude(), 90)
    near(p.latitude(), 0)
    var c = SphericalPoint(-1e-16, 0)
    near(GreatCircleArc(c, b).at(0.5).longitude(), -90)
    var north = GreatCircleArc(SphericalPoint(0, 1e-18), b).at(0.5)
    near(north.latitude(), 90)
    var tiny = GreatCircleArc(SphericalPoint(0, 0), SphericalPoint(1e-198, 0))
    near(tiny.at(0.5).longitude(), 5e-199, 1e-213)


def test_sine_blend_speed_and_reversal() raises:
    for i in range(600):
        var a = site(i)
        var b = site(i * 17 + 2)
        var arc = GreatCircleArc(a, b)
        var back = GreatCircleArc(b, a)
        var d = chord(a, b)
        var (x, y, z) = xyz(a)
        var (u, v, w) = xyz(b)
        for k in range(9):
            var t = Float64(k) / 8
            var p = arc.at(t)
            near(chord(a, p), d * t, 3e-15)
            near(chord(p, back.at(1 - t)), 0, 4e-15)
            var (px, py, pz) = xyz(p)
            var f = sin((1 - t) * d)
            var g = sin(t * d)
            near(px * sin(d), x * f + u * g, 3e-15)
            near(py * sin(d), y * f + v * g, 3e-15)
            near(pz * sin(d), z * f + w * g, 3e-15)


def test_batch_tails_and_endpoints() raises:
    var ts = List[Float64]()
    for k in range(45):
        ts.append(Float64(k % 9) / 8)
    for i in range(17):
        var a = site(i)
        var b = a if not i else site(731 * i)
        var arc = GreatCircleArc(a, b)
        comptime for w in [1, 2, 4, 8]:
            for n in range(41):
                var p = arc.sample[w](ts[1 : n + 1])
                assert_equal(len(p), n)
                for j in range(n):
                    var t = ts[j + 1]
                    near(chord(p[j], arc.at(t)), 0, 3e-15)
                    if t == 0 or t == 1 or not i:
                        assert_true(p[j] == arc.at(t))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
