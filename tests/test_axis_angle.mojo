from std.math import pi, sqrt, inf, nan
from std.testing import TestSuite, assert_true, assert_raises
from datastructures import FixedVectorView, VectorRead, rotation_quaternion


@fieldwise_init
struct UserAxis(VectorRead):
    comptime Element = Float64
    comptime dimension = 3

    var scale: Float64

    def read(self, i: Int) raises -> Float64:
        if i < 0 or i >= 3:
            raise Error("axis coordinate out of bounds")
        return self.scale if i == 2 else 0


def test_basis_and_scales() raises:
    var root_half = sqrt(Float64(0.5))
    for scale in [Float64(1), Float64(1e300), Float64(1e-300)]:
        var q = rotation_quaternion(UserAxis(scale), pi / 2)
        assert_true(abs(q.w - root_half) <= 1e-14)
        assert_true(abs(q.z - root_half) <= 1e-14)
        assert_true(abs(q.x) <= 1e-14 and abs(q.y) <= 1e-14)
        var negative = rotation_quaternion(UserAxis(-scale), -pi / 2)
        assert_true(
            abs(negative.w - q.w) <= 1e-14 and abs(negative.z - q.z) <= 1e-14
        )
    var axis: Array[Float64, 3] = [1, 2, -3]
    for i in range(-32, 33):
        var q = rotation_quaternion(FixedVectorView(axis), Float64(i) * pi / 8)
        var norm2 = q.w * q.w + q.x * q.x + q.y * q.y + q.z * q.z
        assert_true(abs(norm2 - 1) <= 1e-14)
        assert_true(abs(q.y - 2 * q.x) <= 1e-14)
        assert_true(abs(q.z + 3 * q.x) <= 1e-14)
    var identity = rotation_quaternion(UserAxis(2), 0)
    assert_true(
        identity.w == 1
        and identity.x == 0
        and identity.y == 0
        and identity.z == 0
    )


def test_rejections() raises:
    with assert_raises():
        _ = rotation_quaternion(UserAxis(0), 0)
    with assert_raises():
        _ = rotation_quaternion(UserAxis(inf[.float64]()), 1)
    with assert_raises():
        _ = rotation_quaternion(UserAxis(1), nan[.float64]())
    with assert_raises():
        _ = rotation_quaternion(UserAxis(1), inf[.float64]())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
