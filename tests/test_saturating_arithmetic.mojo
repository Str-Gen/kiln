from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    BigInt,
    saturating_add,
    saturating_subtract,
    saturating_multiply,
)


def _exact[d: DType](value: Scalar[d]) raises -> BigInt:
    var raw = bitcast[.uint128](value)
    var result = (
        BigInt.from_unsigned(UInt64(raw >> 64)) << 64
    ) + BigInt.from_unsigned(UInt64(raw))
    comptime if d == DType.int128:
        if value < 0:
            return result - (BigInt(1) << 128)
    return result^


def _check[d: DType](x: Scalar[d], y: Scalar[d]) raises:
    var a = _exact(x)
    var b = _exact(y)
    var lo = _exact(Scalar[d].min)
    var hi = _exact(Scalar[d].max)
    var expected = a + b
    assert_equal(
        _exact(saturating_add(x, y)),
        lo.copy() if expected
        < lo else hi.copy() if expected
        > hi else expected.copy(),
    )
    expected = a - b
    assert_equal(
        _exact(saturating_subtract(x, y)),
        lo.copy() if expected
        < lo else hi.copy() if expected
        > hi else expected.copy(),
    )
    expected = a * b
    assert_equal(
        _exact(saturating_multiply(x, y)),
        lo.copy() if expected
        < lo else hi.copy() if expected
        > hi else expected.copy(),
    )


def test_extreme_boundaries() raises:
    var u = UInt128(1) << 64
    var raw: List[UInt128] = [
        0,
        1,
        2,
        3,
        u - 1,
        u,
        u + 1,
        u << 62,
        (u << 63) - 1,
        u << 63,
        (u << 63) + 1,
        UInt128.max - 1,
        UInt128.max,
    ]
    for x in raw:
        for y in raw:
            _check(x, y)
            _check(bitcast[.int128](x), bitcast[.int128](y))


def test_random_products_near_limit() raises:
    var x = UInt128(991)
    for i in range(1, 513):
        x = x * 6364136223846793005 + 1442695040888963407
        var divisor = (x >> UInt128(i % 126)) | 1
        var near = UInt128.max // divisor
        _check(divisor, near)
        _check(divisor, near + 1)
        var a = Int128((divisor >> 1) | 1)
        var b = Int128.max // a
        _check(a, b)
        _check(-a, b + 1)
        _check(-a, -b)


def test_parallel_lanes() raises:
    var a = SIMD[.int128, 4](Int128.max, Int128.min, -8, 0)
    var b = SIMD[.int128, 4](2, -1, -9, 4)
    for j in range(4):
        assert_true(saturating_add(a, b)[j] == saturating_add(a[j], b[j]))
        assert_true(
            saturating_subtract(a, b)[j] == saturating_subtract(a[j], b[j])
        )
        assert_true(
            saturating_multiply(a, b)[j] == saturating_multiply(a[j], b[j])
        )


def test_unsigned_lanes() raises:
    comptime for width in [1, 2, 4, 8]:
        var a = SIMD[.uint128, width](0)
        var b = SIMD[.uint128, width](0)
        for k in range(129):
            for i in range(width):
                a[i] = UInt128.max >> UInt128((k + i) % 128)
                b[i] = UInt128(i) * UInt128(k)
            var plus = saturating_add(a, b)
            var less = saturating_subtract(a, b)
            var product = saturating_multiply(a, b)
            for i in range(width):
                assert_true(plus[i] == saturating_add(a[i], b[i]))
                assert_true(less[i] == saturating_subtract(a[i], b[i]))
                assert_true(product[i] == saturating_multiply(a[i], b[i]))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
