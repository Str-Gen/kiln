"""Directed bearings from independent tangent projections."""

from std.math import abs, pi, atan2, cos, sin, nextafter
from std.testing import TestSuite, assert_true, assert_raises
from datastructures import SphericalPoint, SphericalError
from spherical_model import site, near, xyz, RAD

comptime PI = Float64(pi)


def _check(got: Float64, want: Float64, eps: Float64 = 2e-14) raises:
    assert_true(got >= 0 and got < 2 * PI)
    near(sin(got), sin(want), eps)
    near(cos(got), cos(want), eps)


def test_cardinals_and_dateline() raises:
    var origin = SphericalPoint(0, 0)
    for sign in [-1, 1]:
        var x = SphericalPoint(Float64(sign * 90), 0)
        var y = SphericalPoint(0, Float64(sign * 70))
        _check(origin.initial_bearing(x), Float64(sign) * PI / 2)
        _check(origin.final_bearing(x), Float64(sign) * PI / 2)
        _check(origin.initial_bearing(y), 0 if sign == 1 else PI)
        _check(origin.final_bearing(y), 0 if sign == 1 else PI)
    var a = SphericalPoint(179, 0)
    var b = SphericalPoint(-179, 0)
    _check(a.initial_bearing(b), PI / 2)
    _check(b.initial_bearing(a), 3 * PI / 2)


def test_polar_frame() raises:
    var north = SphericalPoint(90, 90)
    var south = SphericalPoint(-32, -90)
    for x in range(-180, 181, 15):
        var a = SphericalPoint(Float64(x), 12)
        _check(a.initial_bearing(north), 0)
        _check(a.initial_bearing(south), PI)
        _check(north.initial_bearing(a), PI - Float64(x) * RAD)
        _check(south.initial_bearing(a), Float64(x) * RAD)
        _check(a.final_bearing(north), -Float64(x) * RAD)


def test_ambiguous_and_sub_ulp() raises:
    for y in range(-90, 91):
        var a = SphericalPoint(65, Float64(y))
        var b = SphericalPoint(-115, Float64(-y))
        with assert_raises(error=SphericalError.ambiguous):
            _ = a.initial_bearing(a)
        with assert_raises(error=SphericalError.ambiguous):
            _ = a.final_bearing(b)
    var p = SphericalPoint(0, 0)
    _check(
        p.initial_bearing(
            SphericalPoint(nextafter(Float64(180), Float64(0)), 0)
        ),
        PI / 2,
    )
    _check(
        SphericalPoint(1e-14, 0).initial_bearing(SphericalPoint(180, 0)), PI / 2
    )
    _check(
        SphericalPoint(-1e-14, 0).initial_bearing(SphericalPoint(-180, 0)),
        3 * PI / 2,
    )
    _check(SphericalPoint(-1e-17, 0).initial_bearing(SphericalPoint(0, 45)), 0)
    _check(SphericalPoint(1e-17, 0).initial_bearing(SphericalPoint(0, 45)), 0)


def test_cartesian_tangent_and_reversal() raises:
    for i in range(2500):
        var a = site(i)
        var b = site(i * 17 + 2)
        var (x, y, z) = xyz(b)
        var lon = a.longitude() * RAD
        var lat = a.latitude() * RAD
        var east = y * cos(lon) - x * sin(lon)
        var north = z * cos(lat) - (x * cos(lon) + y * sin(lon)) * sin(lat)
        var h = atan2(east, north)
        _check(a.initial_bearing(b), h, 1e-13)
        _check(b.final_bearing(a), h + PI, 1e-13)
        _check(b.initial_bearing(a), a.final_bearing(b) + PI)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
