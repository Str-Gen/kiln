"""Ray intersections with a tangent plane, including extreme aspects."""

from std.math import abs, pi, sin, cos, tan, hypot, nextafter
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import SphericalPoint, Stereographic, SphericalError
from spherical_model import near, site, chord, xyz, RAD


def test_polar_and_equatorial() raises:
    for s in [-1, 1]:
        var center = SphericalPoint(0, 90 * Float64(s))
        var m = Stereographic(center)
        var a = m.forward(center)
        assert_equal(a.x, 0.0)
        assert_equal(a.y, 0.0)
        var b = m.forward(SphericalPoint(0, 0))
        near(b.x, 0)
        near(b.y, -2 * Float64(s))
        var c = m.forward(SphericalPoint(90, 0))
        near(c.x, 2)
        near(c.y, 0)
        with assert_raises(error=SphericalError.ambiguous):
            _ = m.forward(SphericalPoint(90, -90 * Float64(s)))
    var z = Stereographic(SphericalPoint(0, 0)).forward(SphericalPoint(0, 90))
    near(z.x, 0)
    near(z.y, 2)


def test_cartesian_intersection() raises:
    var origin = SphericalPoint(137.25, -42.5)
    var m = Stereographic(origin)
    var (a, b, c) = xyz(origin)
    var u = origin.longitude() * RAD
    var v = origin.latitude() * RAD
    var pts = List[SphericalPoint]()
    for i in range(522):
        pts.append(site(i))
    comptime for w in [1, 2, 4, 8]:
        var data = m.forward_many[w](pts[1:514])
        assert_equal(len(data), 513)
        assert_equal(len(m.forward_many[w](pts[:0])), 0)
        for i in range(513):
            var p = pts[i + 1]
            var (x, y, z) = xyz(p)
            var k = 2 / (1 + a * x + b * y + c * z)
            var scale = max(Float64(1), hypot(data[i].x, data[i].y))
            near(data[i].x, k * (y * cos(u) - x * sin(u)), 2e-12 * scale)
            near(
                data[i].y,
                k * (z * cos(v) - sin(v) * (x * cos(u) + y * sin(u))),
                2e-12 * scale,
            )
            near(
                hypot(data[i].x, data[i].y),
                2 * tan(chord(origin, p) / 2),
                2e-13 * scale,
            )
            var q = m.forward(p)
            near(q.x, data[i].x, 2e-13 * scale)
            near(q.y, data[i].y, 2e-13 * scale)


def test_near_antipode() raises:
    var origin = SphericalPoint(0, 0)
    var m = Stereographic(origin)
    var x = nextafter(Float64(180), Float64(0))
    var q = m.forward(SphericalPoint(x, 0))
    near(q.x * ((180 - x) * RAD), 4, 2e-14)
    near(q.y, 0)
    with assert_raises(error=SphericalError.overflow):
        _ = m.forward(SphericalPoint(180, 1e-307))
    var other = Stereographic(SphericalPoint(-27, 50))
    comptime for w in [1, 2, 4, 8]:
        for i in range(17):
            var pts = List[SphericalPoint](length=17, fill=origin)
            pts[i] = SphericalPoint(153, -50)
            with assert_raises(error=SphericalError.ambiguous):
                _ = other.forward_many[w](pts)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
