"""Endpoint checks and one-round casts to IEEE binary formats."""

from std.memory import bitcast
from std.sys import size_of
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import checked_float_cast, NumericConversionError as Failure


def _nearest(x: UInt128, p: Int) -> Float64:
    # Double the integer grid until the coefficient fits in p bits.
    var step = UInt128(1)
    var scale = Float64(1)
    while x // step >= UInt128(1) << UInt128(p):
        step *= 2
        scale *= 2
    var a = x // step
    var twice = (x % step) * 2
    if twice > step or (twice == step and a % 2):
        a += 1
    return Float64(UInt64(a)) * scale


def _check[
    source: DType, target: DType
](x: Scalar[source]) raises where (
    source.is_integral() and target.is_floating_point()
):
    var negative = False
    var m = UInt128(x)
    comptime if source.is_signed():
        negative = Bool(x < 0)
        if negative:
            m = (~bitcast[.uint128](Int128(x))) + 1
    var outside = False
    var digits = 53
    comptime if target == DType.float16:
        outside = Bool(m > 65504)
        digits = 11
    elif target == DType.float32:
        outside = Bool(m > UInt128.max - ((UInt128(1) << 104) - 1))
        digits = 24
    if outside:
        if negative:
            with assert_raises(error=Failure.negative_overflow(0)):
                _ = checked_float_cast[target](x)
        else:
            with assert_raises(error=Failure.positive_overflow(0)):
                _ = checked_float_cast[target](x)
        return
    var y = checked_float_cast[target](x)
    var exact = _nearest(m, digits)
    assert_equal(y.cast[.float64](), -exact if negative else exact)
    # macOS has no runtime conversion from 128-bit integers to Float16.
    comptime if not (
        source.is_integral()
        and size_of[source]() == 16
        and target == DType.float16
    ):
        assert_equal(y, x.cast[target]())


def test_all_30_integer_pairs() raises:
    comptime for s in [
        DType.int8,
        DType.uint8,
        DType.int16,
        DType.uint16,
        DType.int32,
        DType.uint32,
        DType.int64,
        DType.uint64,
        DType.int128,
        DType.uint128,
    ]:
        comptime for t in [DType.float16, DType.float32, DType.float64]:
            comptime if s.is_integral() and t.is_floating_point():
                comptime S = Scalar[s]
                for x in [S.min, S.min + 1, S.max, S.max - 1, S(0), S(1)]:
                    _check[s, t](x)
                for j in range(-132, 132):
                    _check[s, t](S(j))
            else:
                comptime assert False


def test_half_range_and_every_integer() raises:
    for i in range(-65510, 65511):
        _check[.int32, .float16](Int32(i))


def test_upper_float32_boundary_is_inclusive() raises:
    var high = UInt128.max << 104
    assert_equal(checked_float_cast[.float32](high), Float32.max_finite)
    assert_equal(checked_float_cast[.float32](high - 1), Float32.max_finite)
    with assert_raises(error=Failure.positive_overflow(0)):
        _ = checked_float_cast[.float32](high + 1)
    assert_equal(checked_float_cast[.float64](UInt128.max), Float64(1 << 128))


def test_power_and_halfway_neighborhoods() raises:
    comptime for dest in [DType.float16, DType.float32, DType.float64]:
        comptime if dest.is_floating_point():
            comptime bits = DType.mantissa_width[dest]()
            comptime limit = 16 if dest == DType.float16 else 128
            for e in range(bits + 1, limit):
                var a = UInt128(1) << UInt128(e)
                var half = a >> UInt128(bits + 1)
                for base in [a, a + half, a + 3 * half, a + 5 * half]:
                    for i in range(-1, 2):
                        var x = base + UInt128(i)
                        _check[.uint128, dest](x)
                        if e < 127:
                            _check[.int128, dest](-Int128(x))


def test_avoid_rounding_through_a_wider_float() raises:
    var u = (UInt64(1) << 63) + (UInt64(1) << 39) + 1
    var f = checked_float_cast[.float32](u)
    assert_equal(bitcast[.uint32](f), UInt32(0x5F000001))
    assert_equal(
        bitcast[.uint32](u.cast[.float64]().cast[.float32]()),
        UInt32(0x5F000000),
    )
    var v = (UInt128(1) << 127) + (UInt128(1) << 103) + 1
    assert_equal(
        bitcast[.uint32](checked_float_cast[.float32](v)), UInt32(0x7F000001)
    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
