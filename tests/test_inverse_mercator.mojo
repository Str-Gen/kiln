"""Inverse cylindrical map at seams, near zero and in the polar limit."""

from std.math import abs, pi, inf, nan, nextafter, log, sqrt
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    SphericalPoint,
    Mercator,
    SphericalError,
    ProjectedPoint,
)
from spherical_model import near, site, chord, RAD


def test_principal_strip() raises:
    var m = Mercator(171)
    near(m.inverse(ProjectedPoint(0, log(1 + sqrt(Float64(2))))).latitude(), 45)
    near(m.inverse(ProjectedPoint(0, 1e-20)).latitude(), 1e-20 / RAD, 1e-30)
    for s in [-1, 1]:
        var z = m.inverse(ProjectedPoint(Float64(s) * Float64(pi), 0))
        near(z.longitude(), -9)
        assert_equal(
            m.inverse(
                ProjectedPoint(
                    0, Float64(s) * nextafter(inf[.float64](), Float64(0))
                )
            ).latitude(),
            Float64(s) * 90,
        )
    for x in [inf[.float64](), nan[.float64](), -inf[.float64]()]:
        with assert_raises(error=SphericalError.coordinate):
            _ = m.inverse(ProjectedPoint(0, x))
        with assert_raises(error=SphericalError.coordinate):
            _ = m.inverse(ProjectedPoint(x, 0))


def test_round_trips() raises:
    var a = List[SphericalPoint]()
    for i in range(520):
        var p = site(i)
        if abs(p.latitude()) < 90:
            a.append(p)
    var m = Mercator(-109)
    var plane = m.forward_many(a)
    comptime for w in [1, 2, 4, 8]:
        var points = m.inverse_many[w](plane[1:514])
        assert_equal(len(points), 513)
        for i in range(513):
            near(chord(points[i], a[i + 1]), 0, 4e-15)
            near(chord(points[i], m.inverse(plane[i + 1])), 0, 4e-15)
        assert_equal(len(m.inverse_many[w](plane[:0])), 0)


def test_reject_outside_strip() raises:
    var m = Mercator()
    comptime for w in [1, 2, 4, 8]:
        for i in range(17):
            var bad = List[ProjectedPoint](length=17, fill=ProjectedPoint(0, 0))
            bad[i] = ProjectedPoint(nextafter(Float64(pi), Float64(4)), 0)
            with assert_raises(error=SphericalError.coordinate):
                _ = m.inverse_many[w](bad)
            bad[i] = ProjectedPoint(0, nan[.float64]())
            with assert_raises(error=SphericalError.coordinate):
                _ = m.inverse_many[w](bad)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
