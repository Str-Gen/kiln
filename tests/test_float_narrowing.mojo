"""All binary16 encodings and direct neighbors of exact midpoints."""

from std.math import nextafter, inf, nan
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import checked_float_cast, NumericConversionError as Failure


def test_all_binary16_encodings() raises:
    for word in range(65536):
        var x = bitcast[.float16](UInt16(word))
        if (word & 0x7C00) == 0x7C00:
            comptime for t in [DType.float16, DType.float32, DType.float64]:
                with assert_raises(error=Failure.nonfinite(0)):
                    _ = checked_float_cast[t](x)
        else:
            assert_equal(
                bitcast[.uint16](checked_float_cast[.float16](x)), UInt16(word)
            )
            var f = checked_float_cast[.float32](x)
            var d = checked_float_cast[.float64](x)
            assert_equal(f, x.cast[.float32]())
            assert_equal(d, x.cast[.float64]())
            assert_equal(
                bitcast[.uint16](checked_float_cast[.float16](f)), UInt16(word)
            )
            assert_equal(
                bitcast[.uint16](checked_float_cast[.float16](d)), UInt16(word)
            )


def test_every_finite_half_midpoint() raises:
    for u in range(0x7BFF):
        var lo = bitcast[.float16](UInt16(u)).cast[.float64]()
        var hi = bitcast[.float16](UInt16(u + 1)).cast[.float64]()
        var middle = (lo + hi) / 2
        for sign in [0, 0x8000]:
            comptime for d in [DType.float32, DType.float64]:
                comptime if d.is_floating_point():
                    var m = middle.cast[d]()
                    var code = 0
                    for y in [nextafter(m, 0), m, nextafter(m, 65504)]:
                        var x = -y if sign else y
                        var got = checked_float_cast[.float16](x)
                        var expected = u + (u % 2 if code == 1 else code // 2)
                        assert_equal(
                            bitcast[.uint16](got), UInt16(expected + sign)
                        )
                        assert_equal(got, x.cast[.float16]())
                        code += 1


def test_float32_subnormals_and_each_binade() raises:
    for exponent in range(255):
        for fraction in [0, 1, 7, 0x123456, 0x7FFFFE, 0x7FFFFF]:
            var u = (exponent << 23) + fraction
            if u == 0x7F7FFFFF:
                continue
            var lo = bitcast[.float32](UInt32(u)).cast[.float64]()
            var hi = bitcast[.float32](UInt32(u + 1)).cast[.float64]()
            var m = (lo + hi) / 2
            for sign in [0, 1 << 31]:
                var step = 0
                for y in [nextafter(m, 0), m, nextafter(m, hi)]:
                    var x = -y if sign else y
                    var got = checked_float_cast[.float32](x)
                    var expected = u + (u % 2 if step == 1 else step // 2)
                    assert_equal(bitcast[.uint32](got), UInt32(expected + sign))
                    assert_equal(got, x.cast[.float32]())
                    step += 1


def test_overflow_is_checked_before_rounding() raises:
    comptime for d in [DType.float16, DType.float32]:
        var limit = Scalar[d].max_finite.cast[.float64]()
        assert_equal(checked_float_cast[d](limit), Scalar[d].max_finite)
        assert_equal(checked_float_cast[d](-limit), -Scalar[d].max_finite)
        for x in [nextafter(limit, Float64.max_finite), Float64.max_finite]:
            with assert_raises(error=Failure.positive_overflow(0)):
                _ = checked_float_cast[d](x)
            with assert_raises(error=Failure.negative_overflow(0)):
                _ = checked_float_cast[d](-x)
    var edge = nextafter(Float32(65504), Float32(65536))
    with assert_raises(error=Failure.positive_overflow(0)):
        _ = checked_float_cast[.float16](edge)
    with assert_raises(error=Failure.negative_overflow(0)):
        _ = checked_float_cast[.float16](-edge)


def test_same_format_widening_and_nonfinites() raises:
    comptime for d in [DType.float32, DType.float64]:
        comptime if d.is_floating_point():
            for x in [
                Scalar[d](0),
                Scalar[d](-0.0),
                Scalar[d].max_finite,
                -Scalar[d].max_finite,
                Scalar[d](13.125),
            ]:
                var direct = x.cast[.float64]()
                var wide = checked_float_cast[.float64](x)
                var same = checked_float_cast[d](x)
                assert_equal(bitcast[.uint64](wide), bitcast[.uint64](direct))
                assert_equal(
                    bitcast[.uint64](same.cast[.float64]()),
                    bitcast[.uint64](direct),
                )
            for bad in [nan[d](), inf[d](), -inf[d]()]:
                comptime for t in [DType.float16, DType.float32, DType.float64]:
                    with assert_raises(error=Failure.nonfinite(0)):
                        _ = checked_float_cast[t](bad)


def test_sign_when_underflowing_to_zero() raises:
    var x = -bitcast[.float64](UInt64(1))
    assert_equal(
        bitcast[.uint32](checked_float_cast[.float32](x)), UInt32(1) << 31
    )
    assert_equal(
        bitcast[.uint16](checked_float_cast[.float16](x)), UInt16(1) << 15
    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
