from std.math import inf, nan, ldexp
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import Quaternion


def _components(
    q: Quaternion,
    w: Float64,
    x: Float64,
    y: Float64,
    z: Float64,
    tolerance: Float64 = 0,
) raises:
    assert_true(abs(q.w - w) <= tolerance)
    assert_true(abs(q.x - x) <= tolerance)
    assert_true(abs(q.y - y) <= tolerance)
    assert_true(abs(q.z - z) <= tolerance)


def test_basis_and_products() raises:
    var i = Quaternion(0, 1, 0, 0)
    var j = Quaternion(0, 0, 1, 0)
    var k = Quaternion(0, 0, 0, 1)
    _components(i.hamilton_product(j), 0, 0, 0, 1)
    _components(j.hamilton_product(i), 0, 0, 0, -1)
    _components(i.hamilton_product(i), -1, 0, 0, 0)
    _components(j.hamilton_product(k), 0, 1, 0, 0)
    _components(k.hamilton_product(i), 0, 0, 1, 0)
    for seed in range(128):
        var a = Quaternion(
            Float64(seed % 5 - 2),
            Float64(seed % 7 - 3),
            Float64(seed % 3 - 1),
            Float64(seed % 11 - 5),
        )
        var b = Quaternion(
            Float64(seed % 13 - 6),
            Float64(seed % 3 - 1),
            Float64(seed % 7 - 3),
            Float64(seed % 5 - 2),
        )
        var r = a.hamilton_product(b)
        var w = a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z
        var x = a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y
        var y = a.w * b.y - a.x * b.z + a.y * b.w + a.z * b.x
        var z = a.w * b.z + a.x * b.y - a.y * b.x + a.z * b.w
        _components(r, w, x, y, z)


def test_exact_lattice_boundaries() raises:
    for exponent in [-481, 479]:
        var scale = ldexp(Float64(1), Int32(exponent))
        var q = Quaternion(scale, scale, scale, scale)
        var r = q.hamilton_product(q.conjugate())
        _components(r, 4 * scale * scale, 0, 0, 0)
    var mixed = Quaternion(ldexp(Float64(1), 479), 1e-300, 0, 0)
    var rotated = mixed.hamilton_product(Quaternion(0, 0, 1, 0))
    _components(rotated, 0, 0, mixed.w, mixed.x)


def test_inverse_and_scaling() raises:
    for scale in [Float64(1), Float64(1e300), Float64(1e-300)]:
        var q = Quaternion(scale, 2 * scale, -scale, scale)
        var inv = q.inverse()
        _components(q.hamilton_product(inv), 1, 0, 0, 0, 1e-14)
        _components(inv.hamilton_product(q), 1, 0, 0, 0, 1e-14)
        var normalized = q.normalized()
        var norm2 = (
            normalized.w * normalized.w
            + normalized.x * normalized.x
            + normalized.y * normalized.y
            + normalized.z * normalized.z
        )
        assert_true(abs(norm2 - 1) < 1e-14)
    var zero = Quaternion(0, 0, 0, 0)
    with assert_raises():
        _ = zero.inverse()
    with assert_raises():
        _ = zero.normalized()
    _components(zero.hamilton_product(Quaternion(1, 2, 3, 4)), 0, 0, 0, 0)
    with assert_raises():
        _ = Quaternion(inf[.float64](), 0, 0, 0)
    with assert_raises():
        _ = Quaternion(nan[.float64](), 0, 0, 0)
    var large = Quaternion(Float64(1.7976931348623157e308), 0, 0, 0)
    with assert_raises():
        _ = large.hamilton_product(Quaternion(2, 0, 0, 0))
    var tiny = Quaternion(1e-320, 0, 0, 0)
    with assert_raises():
        _ = tiny.inverse()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
