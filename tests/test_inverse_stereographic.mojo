"""Inverse stereographic on the whole finite plane."""

from std.math import abs, pi, atan, hypot, inf, nan, nextafter
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import (
    SphericalPoint,
    Stereographic,
    SphericalError,
    ProjectedPoint,
)
from spherical_model import near, site, chord


def test_whole_finite_plane() raises:
    var big = nextafter(inf[.float64](), Float64(0))
    for k in range(9):
        var c = site(k * 101)
        var m = Stereographic(c)
        assert_true(m.inverse(ProjectedPoint(0, 0)) == c)
        for t in [Float64(1), Float64(1e130), Float64(1e200), big]:
            var p = m.inverse(ProjectedPoint(t, -t))
            near(chord(c, p), 2 * atan(t * 0.7071067811865476), 3e-15)
    var equator = Stereographic(SphericalPoint(0, 0))
    near(equator.inverse(ProjectedPoint(-2, 0)).longitude(), -90)
    near(equator.inverse(ProjectedPoint(0, 2)).latitude(), 90)
    near(equator.inverse(ProjectedPoint(0, -2)).latitude(), -90)
    near(
        equator.inverse(ProjectedPoint(1e-20, 0)).longitude(),
        1e-20 * 180 / Float64(pi),
        1e-30,
    )


def test_radial_law() raises:
    for c in [
        SphericalPoint(0, 90),
        SphericalPoint(0, -90),
        SphericalPoint(165, -24),
        SphericalPoint(-179, 0),
    ]:
        var m = Stereographic(c)
        var points = List[ProjectedPoint]()
        for i in range(522):
            points.append(
                ProjectedPoint(
                    Float64((i * 37) % 109 - 54) / 4,
                    Float64((i * 139) % 101 - 50) / 8,
                )
            )
        comptime for w in [1, 2, 4, 8]:
            var sky = m.inverse_many[w](points[1:514])
            assert_equal(len(sky), 513)
            assert_equal(len(m.inverse_many[w](points[:0])), 0)
            var xy = m.forward_many[w](sky)
            for i in range(513):
                var p = points[i + 1]
                var r = hypot(p.x, p.y)
                near(chord(c, sky[i]), 2 * atan(r / 2), 3e-15)
                near(xy[i].x, p.x, 2e-13)
                near(xy[i].y, p.y, 2e-13)
                near(chord(sky[i], m.inverse(p)), 0, 3e-15)


def test_nonfinite_and_limits() raises:
    var m = Stereographic(SphericalPoint(12, 21))
    var big = nextafter(inf[.float64](), Float64(0))
    comptime for w in [1, 2, 4, 8]:
        var pts = List[ProjectedPoint](length=17, fill=ProjectedPoint(big, big))
        var sky = m.inverse_many[w](pts)
        for p in sky:
            near(p.latitude(), -21)
            near(p.longitude(), -168)
        for i in range(17):
            pts[i] = ProjectedPoint(inf[.float64](), 0)
            with assert_raises(error=SphericalError.coordinate):
                _ = m.inverse_many[w](pts)
            pts[i] = ProjectedPoint(0, nan[.float64]())
            with assert_raises(error=SphericalError.coordinate):
                _ = m.inverse_many[w](pts)
            pts[i] = ProjectedPoint(0, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
