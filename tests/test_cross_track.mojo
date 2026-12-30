"""Signed distances and nearest positions on oriented spherical segments."""

from std.math import abs, pi, sin, sqrt, inf
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import SphericalPoint, SphericalError, GreatCircleArc
from spherical_model import site, xyz, chord, near, RAD


def test_equator_and_direction() raises:
    var a = SphericalPoint(0, 0)
    var b = SphericalPoint(90, 0)
    var arc = GreatCircleArc(a, b)
    var back = GreatCircleArc(b, a)
    for y in range(-90, 91):
        var p = SphericalPoint(30, Float64(y))
        near(arc.cross_track(p), Float64(y) * RAD, 2e-15)
        near(back.cross_track(p), -Float64(y) * RAD, 2e-15)
        near(arc.distance_to(p, 2), Float64(abs(y)) * RAD * 2, 4e-15)
        if abs(y) < 90:
            var (q, t) = arc.closest(p)
            near(t, Float64(1) / 3, 1e-15)
            near(chord(q, SphericalPoint(30, 0)), 0, 1e-15)
    var (first, t) = arc.closest(SphericalPoint(0, 90))
    assert_true(first == a)
    assert_equal(t, 0.0)


def test_projection_outside_and_dateline() raises:
    var a = SphericalPoint(170, 0)
    var b = SphericalPoint(-170, 0)
    var arc = GreatCircleArc(a, b)
    for x in [30, 110, 159, 169, -169, -121, -21]:
        var p = SphericalPoint(Float64(x), 0)
        near(arc.cross_track(p), 0, 1e-15)
        near(arc.distance_to(p), Float64(170 - abs(x)) * RAD, 1e-15)
        var (q, t) = arc.closest(p)
        assert_true(q == (a if x > 0 else b))
        assert_equal(t, 0.0 if x > 0 else 1.0)
    var (q, t) = arc.closest(SphericalPoint(180, 45))
    near(t, 0.5)
    near(q.central_angle(SphericalPoint(180, 0)), 0, 1e-15)


def test_normal_and_sampled_minimum() raises:
    for i in range(500):
        var a = site(i)
        var b = site(i * 17 + 2)
        var p = site(i * 823 + 999)
        var (x, y, z) = xyz(a)
        var (u, v, w) = xyz(b)
        var (l, m, n) = xyz(p)
        var e = y * w - z * v
        var f = z * u - x * w
        var g = x * v - y * u
        var arc = GreatCircleArc(a, b)
        var back = GreatCircleArc(b, a)
        var h = arc.cross_track(p)
        near(
            sin(h), (e * l + f * m + g * n) / sqrt(e * e + f * f + g * g), 2e-14
        )
        near(back.cross_track(p), -h, 4e-15)
        var d = arc.distance_to(p)
        near(back.distance_to(p), d, 4e-15)
        assert_true(d + 2e-15 >= abs(h))
        var (q, t) = arc.closest(p)
        assert_true(t >= 0 and t <= 1)
        near(chord(q, p), d, 4e-15)
        near(chord(a, q), t * arc.angle(), 4e-15)
        assert_equal(arc.distance_to(a), 0.0)
        assert_equal(arc.cross_track(b), 0.0)
        for k in range(33):
            var sample = arc.at(Float64(k) / 32)
            assert_true(d <= chord(p, sample) + 3e-15)
            near(arc.distance_to(sample), 0, 2e-15)


def test_constant_arc_and_scales() raises:
    var a = SphericalPoint(-90, -50)
    var p = SphericalPoint(90, 50)
    var arc = GreatCircleArc(a, a)
    near(arc.distance_to(p), Float64(pi))
    var (q, t) = arc.closest(p)
    assert_true(q == a)
    assert_equal(t, 0.0)
    with assert_raises(error=SphericalError.ambiguous):
        _ = arc.cross_track(a)
    with assert_raises(error=SphericalError.radius):
        _ = arc.distance_to(a, inf[.float64]())
    with assert_raises(error=SphericalError.overflow):
        _ = arc.distance_to(p, Float64.max_finite)
    var valid = GreatCircleArc(SphericalPoint(0, 0), SphericalPoint(30, 0))
    with assert_raises(error=SphericalError.radius):
        _ = valid.cross_track(a, 0)
    with assert_raises(error=SphericalError.overflow):
        _ = valid.cross_track(SphericalPoint(0, -90), Float64.max_finite)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
