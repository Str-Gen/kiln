from std.math import pi, nan
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import (
    FixedVectorView,
    Quaternion,
    rotation_quaternion,
    rotate_vector,
)


def test_basis_and_sign() raises:
    var axis: Array[Float64, 3] = [0, 0, 1]
    var v: Array[Float64, 3] = [1, 0, 0]
    var q = rotation_quaternion(FixedVectorView(axis), pi / 2)
    var r = rotate_vector(q, FixedVectorView(v))
    assert_true(
        abs(r[0]) < 1e-14 and abs(r[1] - 1) < 1e-14 and abs(r[2]) < 1e-14
    )
    var neg = Quaternion(-q.w, -q.x, -q.y, -q.z)
    var s = rotate_vector(neg, FixedVectorView(v))
    for i in range(3):
        assert_true(abs(r[i] - s[i]) < 1e-14)
    var scaled = Quaternion(q.w * 1e300, q.x * 1e300, q.y * 1e300, q.z * 1e300)
    var t = rotate_vector(scaled, FixedVectorView(v))
    for i in range(3):
        assert_true(abs(r[i] - t[i]) < 1e-14)


def test_composition_and_extremes() raises:
    var a: Array[Float64, 3] = [1, 0, 0]
    var b: Array[Float64, 3] = [0, 1, 0]
    var v: Array[Float64, 3] = [1, 2, 3]
    var q = rotation_quaternion(FixedVectorView(a), pi / 3)
    var p = rotation_quaternion(FixedVectorView(b), pi / 4)
    var first = rotate_vector(p, FixedVectorView(v))
    var sequential = rotate_vector(q, FixedVectorView(first))
    var composed = rotate_vector(q.hamilton_product(p), FixedVectorView(v))
    for i in range(3):
        assert_true(abs(sequential[i] - composed[i]) <= 1e-13)
    var extreme: Array[Float64, 3] = [
        Float64(1.7976931348623157e308),
        1e-300,
        -Float64(1.7976931348623157e308),
    ]
    var r = rotate_vector(Quaternion(1, 0, 0, 0), FixedVectorView(extreme))
    assert_equal(r[0], extreme[0])
    assert_equal(r[1], extreme[1])
    assert_equal(r[2], extreme[2])
    var flip = rotate_vector(Quaternion(0, 1, 0, 0), FixedVectorView(extreme))
    assert_equal(flip[0], extreme[0])
    assert_equal(flip[1], -extreme[1])
    assert_equal(flip[2], -extreme[2])
    with assert_raises():
        _ = rotate_vector(Quaternion(0, 0, 0, 0), FixedVectorView(v))
    v[0] = nan[.float64]()
    with assert_raises():
        _ = rotate_vector(q, FixedVectorView(v))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
