"""Independent models using arbitrarily large signed integers."""
from std.memory import bitcast
from std.testing import assert_equal, assert_true
from datastructures import BigInt, WideIntegerError, checked_multiply_add


def exact[d: DType](value: Scalar[d]) raises -> BigInt:
    var raw = bitcast[.uint128](value)
    var result = (
        BigInt.from_unsigned(UInt64(raw >> 64)) << 64
    ) + BigInt.from_unsigned(UInt64(raw))
    comptime if d == DType.int128:
        if value < 0:
            return result - (BigInt(1) << 128)
    return result^


def check_sum[d: DType](x: Scalar[d], y: Scalar[d], z: Scalar[d]) raises:
    var want = exact(x) * exact(y) + exact(z)
    var valid = exact(Scalar[d].min) <= want and want <= exact(Scalar[d].max)
    var got: Scalar[d]
    try:
        got = checked_multiply_add(x, y, z)
    except err:
        assert_equal(err, WideIntegerError.overflow)
        assert_true(not valid)
        return
    assert_true(valid)
    assert_equal(exact(got), want)
    assert_equal(got, x * y + z)


def check_lanes[d: DType, w: SIMDLength]() raises:
    var x = SIMD[d, w](19)
    var y = SIMD[d, w](7)
    var z = SIMD[d, w](3)
    comptime for i in range(Int(w)):
        x[i] += Scalar[d](i)
    assert_equal(checked_multiply_add(x, y, z), x * y + z)
    for i in range(Int(w)):
        var bad = x
        bad[i] = Scalar[d].max
        try:
            _ = checked_multiply_add(bad, y, z)
        except err:
            assert_equal(err, WideIntegerError.overflow)
            continue
        assert_true(False)
