"""Independent Cartesian formulas for points on the unit sphere."""

from std.math import abs, sin, cos, pi, atan2, hypot
from std.testing import assert_true
from datastructures import SphericalPoint

comptime RAD = Float64(pi) / 180


def near(got: Float64, want: Float64, eps: Float64 = 1e-13) raises:
    assert_true(
        abs(got - want) <= eps,
        String("got ", got, ", expected ", want, ", budget ", eps),
    )


def xyz(p: SphericalPoint) -> Tuple[Float64, Float64, Float64]:
    var x = p.longitude() * RAD
    var y = p.latitude() * RAD
    return cos(y) * cos(x), cos(y) * sin(x), sin(y)


def chord(a: SphericalPoint, b: SphericalPoint) -> Float64:
    var (x, y, z) = xyz(a)
    var (u, v, w) = xyz(b)
    return 2 * atan2(
        hypot(hypot(x - u, y - v), z - w), hypot(hypot(x + u, y + v), z + w)
    )


def site(i: Int) raises -> SphericalPoint:
    return SphericalPoint(
        Float64((i * 1423 + 917) % 2881 - 1440) / 8,
        Float64((i * 751 + 317) % 1441 - 720) / 8,
    )
