"""Principal strip and stable northing near either pole."""

from std.math import abs, pi, log, tan, inf, nan, nextafter
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import SphericalPoint, Mercator, SphericalError
from spherical_model import near, site, RAD


def test_equator_and_cut() raises:
    var m = Mercator(170)
    var z = m.forward(SphericalPoint(170, 0))
    assert_equal(z.x, 0.0)
    assert_equal(z.y, 0.0)
    near(m.forward(SphericalPoint(-179, 0)).x, 11 * RAD)
    near(m.forward(SphericalPoint(-10, 0)).x, -Float64(pi))
    near(Mercator(-170).forward(SphericalPoint(179, 0)).x, -11 * RAD)
    near(Mercator(180).forward(SphericalPoint(0, 0)).x, -Float64(pi))
    for bad in [Float64(181), Float64(-181), inf[.float64](), nan[.float64]()]:
        with assert_raises(error=SphericalError.coordinate):
            _ = Mercator(bad)


def test_seam_residual() raises:
    var west = nextafter(Float64(180), Float64(0))
    var p = SphericalPoint(-180, 0)
    var m = Mercator(west)
    near(m.forward(p).x, (180 - west) * RAD, 1e-29)
    # A true difference just below 180 rounds to exactly 180.
    var a = Mercator(-2e-14)
    var b = SphericalPoint(west, 0)
    assert_true(a.forward(b).x > 3)
    var sites = List[SphericalPoint](length=17, fill=b)
    comptime for w in [1, 2, 4, 8]:
        for z in a.forward_many[w](sites):
            assert_true(z.x > 3)


def test_both_poles() raises:
    var m = Mercator()
    for s in [-1, 1]:
        var y = Float64(s) * nextafter(Float64(90), Float64(0))
        var projected = m.forward(SphericalPoint(0, y))
        near(projected.y, Float64(s) * log(2 / ((90 - abs(y)) * RAD)), 2e-13)
        with assert_raises(error=SphericalError.coordinate):
            _ = m.forward(SphericalPoint(0, 90 * Float64(s)))
    near(m.forward(SphericalPoint(0, 1e-14)).y, 1e-14 * RAD, 1e-30)


def test_many_log_tangent() raises:
    var m = Mercator(-121.5)
    var points = List[SphericalPoint]()
    for i in range(522):
        var p = site(i)
        if abs(p.latitude()) < 90:
            points.append(p)
    var span = points[1:514]
    comptime for w in [1, 2, 4, 8]:
        var output = m.forward_many[w](span)
        assert_equal(len(output), 513)
        for i in range(len(span)):
            var p = span[i]
            var delta = p.longitude() + 121.5
            if delta >= 180:
                delta -= 360
            near(output[i].x, delta * RAD)
            near(
                output[i].y,
                log(tan(Float64(pi) / 4 + p.latitude() * RAD / 2)),
                2e-12,
            )
            near(output[i].y, m.forward(p).y, 1e-13)
        assert_equal(len(m.forward_many[w](points[:0])), 0)
        for i in range(17):
            var bad = List[SphericalPoint](length=17, fill=points[0])
            bad[i] = SphericalPoint(0, 90)
            with assert_raises(error=SphericalError.coordinate):
                _ = m.forward_many[w](bad)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
