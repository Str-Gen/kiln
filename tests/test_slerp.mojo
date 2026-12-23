from std.math import pi, sqrt, nan, inf, sin, cos
from std.testing import TestSuite, assert_true, assert_raises
from datastructures import (
    FixedVectorView,
    Quaternion,
    rotation_quaternion,
    rotate_vector,
    slerp_shortest,
)


def _same(a: Quaternion, b: Quaternion, tol: Float64 = 1e-13) raises:
    assert_true(
        abs(a.w - b.w) <= tol
        and abs(a.x - b.x) <= tol
        and abs(a.y - b.y) <= tol
        and abs(a.z - b.z) <= tol
    )


def test_endpoints_and_half_arc() raises:
    var a = Quaternion(10, 0, 0, 0)
    var b = Quaternion(0, 0, 0, 7)
    _same(slerp_shortest(a, b, 0), Quaternion(1, 0, 0, 0))
    _same(slerp_shortest(a, b, 1), Quaternion(0, 0, 0, 1))
    var mid = slerp_shortest(a, b, 0.5)
    var root_half = sqrt(Float64(0.5))
    _same(mid, Quaternion(root_half, 0, 0, root_half))
    var point: Array[Float64, 3] = [1, 0, 0]
    var rotated = rotate_vector(mid, FixedVectorView(point))
    assert_true(abs(rotated[0]) <= 1e-13 and abs(rotated[1] - 1) <= 1e-13)
    var neg = Quaternion(0, 0, 0, -7)
    _same(slerp_shortest(a, neg, 0.5), Quaternion(root_half, 0, 0, -root_half))


def test_sign_and_near_coincidence() raises:
    var axis: Array[Float64, 3] = [1, 2, 3]
    var a = Quaternion(1, 0, 0, 0)
    for i in range(1, 33):
        var angle = Float64(i) * pi / 64
        var b = rotation_quaternion(FixedVectorView(axis), angle)
        var neg = Quaternion(-b.w, -b.x, -b.y, -b.z)
        for step in range(5):
            var t = Float64(step) / 4
            var expected = rotation_quaternion(FixedVectorView(axis), angle * t)
            _same(slerp_shortest(a, b, t), expected)
            _same(slerp_shortest(a, neg, t), expected)
    var tiny = rotation_quaternion(FixedVectorView(axis), 1e-12)
    _same(
        slerp_shortest(a, tiny, 0.5),
        rotation_quaternion(FixedVectorView(axis), 5e-13),
        1e-16,
    )
    _same(slerp_shortest(a, Quaternion(-1, 0, 0, 0), 0.3), a)


def test_near_orthogonal_sign() raises:
    var a = Quaternion(1, 1, 0, 0)
    var b = Quaternion(-1, 0.9999999999999998, 0, 0)
    var normalized = b.normalized()
    var result = slerp_shortest(a, b, 1)
    _same(result, Quaternion(-normalized.w, -normalized.x, 0, 0))


def test_rejections() raises:
    var a = Quaternion(1, 0, 0, 0)
    var b = Quaternion(0, 0, 0, 1)
    with assert_raises():
        _ = slerp_shortest(a, b, -0.1)
    with assert_raises():
        _ = slerp_shortest(a, b, 1.1)
    with assert_raises():
        _ = slerp_shortest(a, b, nan[.float64]())
    with assert_raises():
        _ = slerp_shortest(a, b, inf[.float64]())
    with assert_raises():
        _ = slerp_shortest(a, Quaternion(0, 0, 0, 0), 0.5)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
