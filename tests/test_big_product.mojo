from std.collections import Span
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import BigInt, BigIntError
from datastructures._big_product import (
    _KARATSUBA_LIMBS,
    _SQUARE_KARATSUBA_LIMBS,
    _TRANSFORM_LIMBS,
    _karatsuba,
    _multiply_blocks,
    _multiply_limbs,
    _transform_product,
)


def product(a: UInt64, b: UInt64) -> BigInt:
    var w = UInt128(a) * UInt128(b)
    var bytes = Array[UInt8, 16](fill=0)
    for i in range(16):
        bytes[i] = UInt8(w)
        w >>= 8
    return BigInt.from_magnitude(Span(bytes), big_endian=False)


def test_two_word_products() raises:
    for a in [
        UInt64(0),
        1,
        2,
        4294967295,
        4294967296,
        UInt64.max - 1,
        UInt64.max,
    ]:
        for b in [UInt64(0), 1, 17, 4294967295, 4294967297, UInt64.max]:
            var x = BigInt.from_unsigned(a)
            var y = BigInt.from_unsigned(b)
            var z = product(a, b)
            assert_equal(x * y, z)
            assert_equal((-x) * y, -z)
            assert_equal(x * (-y), -z)
            assert_equal((-x) * (-y), z)


def test_long_carries_and_unbalanced_operands() raises:
    var one = BigInt(1)
    var power = one.copy()
    var q = BigInt.from_unsigned(UInt64.max)
    for i in range(1, 2049):
        power = power + power
        if i % 31 == 0 or i % 32 == 0:
            var x = power - one
            assert_equal(x * x, power * power - power - power + one)
            assert_equal(x * q + q, power * q)
            assert_equal(q * x, x * q)
            assert_equal(x * BigInt(), BigInt())
    assert_equal((q * q).to_string(16), "fffffffffffffffe0000000000000001")


def limbs(count: Int, mut seed: UInt64) -> List[UInt64]:
    # Mix long runs of zero and one bits with random limbs.
    var result = List[UInt64](capacity=count)
    for _ in range(count):
        seed = seed * UInt64(6364136223846793005) + 1442695040888963407
        var kind = (seed >> 60) % 4
        if kind == 0:
            result.append(0)
        elif kind == 1:
            result.append(UInt64.max)
        else:
            result.append(seed ^ (seed >> 29))
    return result^


def model(x: List[UInt64], y: List[UInt64]) -> List[UInt64]:
    # Column sums over base-2^16 digits, with one final carry pass.
    var n = len(x) + len(y)
    var low = List[UInt64](length=4 * n, fill=0)
    var a = List[UInt64]()
    var b = List[UInt64]()
    for value in x:
        for k in range(4):
            a.append((value >> UInt64(16 * k)) & 0xFFFF)
    for value in y:
        for k in range(4):
            b.append((value >> UInt64(16 * k)) & 0xFFFF)
    for i in range(len(a)):
        for j in range(len(b)):
            low[i + j] += a[i] * b[j]
    var result = List[UInt64](length=n, fill=0)
    var carry = UInt64(0)
    for i in range(4 * n):
        carry += low[i]
        result[i // 4] |= (carry & 0xFFFF) << UInt64(16 * (i % 4))
        carry >>= 16
    return result^


def test_every_tier_against_column_sums() raises:
    var seed = UInt64(20261230)
    for size in range(1, 71):
        var x = limbs(size, seed)
        var y = limbs(size, seed)
        var expected = model(x, y)
        var square = model(x, x)
        var z = List[UInt64](length=2 * size, fill=7)
        _transform_product[False](Span(z), Span(x), Span(y))
        assert_equal(z, expected)
        _transform_product[True](Span(z), Span(x), Span(x))
        assert_equal(z, square)
        _multiply_limbs[False](Span(z), Span(x), Span(y))
        assert_equal(z, expected)
        _multiply_limbs[True](Span(z), Span(x), Span(x))
        assert_equal(z, square)
        if size > 1:
            _karatsuba[False](Span(z), Span(x), Span(y))
            assert_equal(z, expected)
            _karatsuba[True](Span(z), Span(x), Span(x))
            assert_equal(z, square)
        var longer = limbs(3 * size + size // 2, seed)
        var wide = List[UInt64](length=size + len(longer), fill=7)
        var both = model(x, longer)
        _multiply_blocks(Span(wide), Span(x), Span(longer), size)
        assert_equal(wide, both)
        _transform_product[False](Span(wide), Span(x), Span(longer))
        assert_equal(wide, both)


def test_cutoffs_and_unbalanced_lengths() raises:
    var seed = UInt64(77)
    for m in [
        _KARATSUBA_LIMBS - 1,
        _KARATSUBA_LIMBS,
        _KARATSUBA_LIMBS + 1,
        _SQUARE_KARATSUBA_LIMBS - 1,
        _SQUARE_KARATSUBA_LIMBS,
        _SQUARE_KARATSUBA_LIMBS + 1,
        257,
    ]:
        for n in [m, m + 1, 2 * m - 1, 2 * m, 3 * m + 5, 600]:
            var x = limbs(m, seed)
            var y = limbs(n, seed)
            var z = List[UInt64](length=m + n, fill=7)
            _multiply_limbs[False](Span(z), Span(x), Span(y))
            assert_equal(z, model(x, y))
    for m, n in [
        (_TRANSFORM_LIMBS - 1, _TRANSFORM_LIMBS - 1),
        (_TRANSFORM_LIMBS, _TRANSFORM_LIMBS),
        (_TRANSFORM_LIMBS, 4 * _TRANSFORM_LIMBS + 9),
    ]:
        var x = limbs(m, seed)
        var y = limbs(n, seed)
        var z = List[UInt64](length=m + n, fill=7)
        _multiply_limbs[False](Span(z), Span(x), Span(y))
        assert_equal(z, model(x, y))


def test_largest_coefficients() raises:
    # (2^k-1)^2 = 2^2k - 2^(k+1) + 1 maximizes every digit product.
    var one = BigInt(1)
    for size in [1024, 3071, 3072, 4096, 4097, 6144]:
        var power = one << (64 * size)
        var x = power - one
        var y = x.copy()
        var expected = (one << (128 * size)) - power - power + one
        assert_equal(x * x, expected)
        assert_equal(x * y, expected)
        assert_equal(x * -y, -expected)


def test_powers() raises:
    for base in [-7, -2, -1, 0, 1, 2, 3, 10]:
        var expected = BigInt(1)
        for exponent in range(70):
            assert_equal(BigInt(base).pow(exponent), expected)
            assert_equal(BigInt(base) ** exponent, expected)
            expected = expected * BigInt(base)
    assert_equal(BigInt(2).pow(100003), BigInt(1) << 100003)
    assert_equal(BigInt(10).pow(5000).to_string(), "1" + "0" * 5000)
    assert_equal(BigInt(-1).pow(Int.max), BigInt(-1))
    assert_equal(BigInt(0).pow(Int.max), BigInt())
    with assert_raises[BigIntError]():
        _ = BigInt(2).pow(-1)
    with assert_raises[BigIntError]():
        _ = BigInt(2).pow(Int.max)


def test_factorial() raises:
    var value = BigInt(1)
    for i in range(2, 51):
        value = value * BigInt(i)
    assert_equal(
        String(value),
        "30414093201713378043612608166064768844377641568960512000000000000",
    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
