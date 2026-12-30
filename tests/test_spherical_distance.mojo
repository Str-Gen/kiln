"""Angles on a sphere including ill-conditioned endpoint cases."""

from std.math import abs, inf, nan, pi, nextafter
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import SphericalPoint, SphericalError
from spherical_model import near, chord, site, RAD


def test_coordinate_contract() raises:
    assert_true(SphericalPoint(-180, 5) == SphericalPoint(180, 5))
    assert_equal(SphericalPoint(180, 5).longitude(), -180.0)
    assert_equal(SphericalPoint(160, 90).longitude(), 0.0)
    assert_true(SphericalPoint(132, -90) == SphericalPoint(-73, -90))
    assert_equal(SphericalPoint(39, -45).latitude(), -45.0)
    for x in [
        inf[.float64](),
        -inf[.float64](),
        nan[.float64](),
        Float64(181),
        Float64(-181),
    ]:
        with assert_raises(error=SphericalError.coordinate):
            _ = SphericalPoint(x, 0)
        with assert_raises(error=SphericalError.coordinate):
            _ = SphericalPoint(0, x)
    with assert_raises(error=SphericalError.coordinate):
        _ = SphericalPoint(0, 90.00001)


def test_cardinal_meridian_and_dateline() raises:
    var a = SphericalPoint(0, 0)
    assert_equal(a.central_angle(a), 0.0)
    near(a.distance(SphericalPoint(-180, 0), 2), 2 * Float64(pi))
    near(a.distance(SphericalPoint(95, 90)), Float64(pi) / 2)
    near(
        SphericalPoint(179, 0).distance(SphericalPoint(-179, 0), 6371),
        6371 * 2 * RAD,
    )
    for i in range(-90, 91):
        var p = SphericalPoint(-120, Float64(i))
        near(
            p.central_angle(SphericalPoint(-120, 23)),
            Float64(abs(i - 23)) * RAD,
            2e-15,
        )
        near(
            p.central_angle(SphericalPoint(60, Float64(-i))), Float64(pi), 2e-15
        )
        assert_equal(p.central_angle(p), 0.0)


def test_tiny_offsets_survive() raises:
    var a = SphericalPoint(0, 10)
    var d = nextafter(Float64(10), Float64(11)) - 10
    near(a.central_angle(SphericalPoint(0, 10 + d)), d * RAD, 1e-30)
    var t = nextafter(Float64(180), Float64(0))
    near(
        SphericalPoint(t, 0).central_angle(SphericalPoint(-t, 0)),
        2 * (180 - t) * RAD,
        2e-29,
    )
    near(
        SphericalPoint(0, 0).central_angle(SphericalPoint(179.999999, 0)),
        179.999999 * RAD,
        1e-15,
    )
    var pole = nextafter(Float64(90), Float64(0))
    near(
        SphericalPoint(-90, pole).central_angle(SphericalPoint(90, pole)),
        2 * (90 - pole) * RAD,
        1e-29,
    )
    near(
        SphericalPoint(0, 0).central_angle(SphericalPoint(1e-198, 0)),
        1e-198 * RAD,
        1e-213,
    )


def test_cartesian_chords_and_triangles() raises:
    for i in range(1200):
        var a = site(i)
        var b = site(i * 17 + 2)
        var c = site(i * 137 + 87)
        var d = a.central_angle(b)
        near(d, chord(a, b), 3e-15)
        near(d, b.central_angle(a), 3e-15)
        assert_true(d >= 0 and d <= Float64(pi))
        assert_true(d <= a.central_angle(c) + c.central_angle(b) + 2e-15)


def test_widths_subspans_and_invalid_scale() raises:
    var a = SphericalPoint(18, 9)
    var pts = List[SphericalPoint]()
    for i in range(70):
        pts.append(site(i))
    pts[2] = a
    pts[5] = SphericalPoint(-162, -9)
    pts[8] = SphericalPoint(173, 90)
    comptime for w in [1, 2, 4, 8]:
        for n in range(69):
            var d = a.distances[w](pts[1 : 1 + n], 2.5)
            assert_equal(len(d), n)
            for i in range(n):
                near(d[i], a.distance(pts[1 + i], 2.5), 1e-14)
                near(d[i], 2.5 * chord(a, pts[1 + i]), 1e-14)
    for r in [Float64(0), Float64(-1), inf[.float64](), nan[.float64]()]:
        with assert_raises(error=SphericalError.radius):
            _ = a.distance(a, r)
        with assert_raises(error=SphericalError.radius):
            _ = a.distances[1](pts[0:0], r)
    with assert_raises(error=SphericalError.overflow):
        _ = a.distance(pts[5], Float64.max_finite)
    with assert_raises(error=SphericalError.overflow):
        _ = a.distances[4](pts, Float64.max_finite)


def test_half_angle_switches_and_underflow_lanes() raises:
    for source in [-180, -90, 0, 90]:
        var a = SphericalPoint(Float64(source), -20)
        var v = List[SphericalPoint]()
        for x in range(-180, 181, 90):
            for y in range(-90, 91, 5):
                v.append(SphericalPoint(Float64(x), Float64(y)))
        var d = a.distances[8](v)
        for j in range(len(v)):
            near(d[j], chord(a, v[j]), 2e-15)
    var a = SphericalPoint(0, 0)
    var v = List[SphericalPoint]()
    for delta in [
        Float64(0),
        Float64(1e-300),
        Float64(1e-200),
        Float64(1e-154),
        Float64(1e-140),
        Float64(1e-12),
        Float64(0.25),
        Float64(180),
    ]:
        v.append(SphericalPoint(delta, 0))
    comptime for w in [1, 2, 4, 8]:
        var d = a.distances[w](v)
        for j in range(len(v)):
            var want = abs(v[j].longitude()) * RAD
            near(d[j], want, 2e-15 * want)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
