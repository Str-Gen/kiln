from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import BigInt, BigRational, BigRationalError


def _bits(x: BigRational) -> UInt64:
    return bitcast[.uint64](x.to_float64())


def test_exact_binary_inputs() raises:
    var x = UInt64(20261227)
    for _ in range(4096):
        x = x * 6364136223846793005 + 1442695040888963407
        var raw = x
        if ((raw >> 52) & 2047) == 2047:
            raw ^= UInt64(1) << 52
        var exact = BigRational.from_float64(bitcast[.float64](raw))
        assert_equal(_bits(exact), raw)
    assert_equal(_bits(BigRational.from_float64(-0.0)), UInt64(0))
    assert_equal(BigRational.from_float64(-0.625), BigRational(-5, 8))
    var bad: List[UInt64] = [
        0x7FF0000000000000,
        0xFFF0000000000000,
        0x7FF8000000000000,
    ]
    for v in bad:
        with assert_raises[BigRationalError]():
            _ = BigRational.from_float64(bitcast[.float64](v))


def test_midpoints_and_subnormals() raises:
    var one = BigInt(1)
    var denominator = one << 1075
    for i in [
        0,
        1,
        2,
        9,
        44,
        63,
        64,
        65,
        4503599627370495,
        4503599627370496,
        9007199254740991,
    ]:
        var numerator = BigInt(2 * i + 1)
        var mid = BigRational(numerator.copy(), denominator.copy())
        var near = BigRational(one.copy(), one << 1200)
        assert_equal(_bits(mid), UInt64(i + (i & 1)))
        assert_equal(_bits(-mid), UInt64(i + (i & 1)) | (UInt64(1) << 63))
        assert_equal(_bits(mid - near), UInt64(i))
        assert_equal(_bits(mid + near), UInt64(i + 1))
    assert_equal(_bits(BigRational(-one, one << 3000)), UInt64(1) << 63)


def test_binade_carry_and_overflow() raises:
    var one = BigInt(1)
    var boundary = (one << 1024) - (one << 970)
    assert_equal(
        _bits(BigRational(boundary - one, one.copy())),
        UInt64(0x7FEFFFFFFFFFFFFF),
    )
    assert_equal(
        _bits(BigRational(boundary.copy(), one.copy())),
        UInt64(0x7FF0000000000000),
    )
    assert_equal(
        _bits(BigRational(-(one << 5000), one.copy())),
        UInt64(0xFFF0000000000000),
    )
    for i in range(257):
        var n = (one << 53) + BigInt(2 * i + 1)
        assert_equal(
            _bits(BigRational(n^, one << 53)),
            UInt64(0x3FF0000000000000) + UInt64(i + (i & 1)),
        )


def test_direct_machine_rounding() raises:
    for i in range(1, 8193):
        var n = 7919 * i - 1234567
        var d = i * 23
        assert_equal(BigRational(n, d).to_float64(), Float64(n) / Float64(d))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
