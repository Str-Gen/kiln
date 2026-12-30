"""Exactness, clipping and error precedence at binary grid boundaries."""

from std.math import nan, inf, nextafter
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    checked_float_cast,
    FloatCastMode,
    NumericConversionError as Failure,
)


def test_integral_precision_from_exact_spacing() raises:
    comptime for target in [DType.float16, DType.float32, DType.float64]:
        comptime if target.is_floating_point():
            comptime f = DType.mantissa_width[target]()
            for i in range(f, min(128, DType.max_exponent[target]())):
                var base = UInt128(1) << UInt128(i)
                var step = UInt128(1) << UInt128(i - f)
                for k in range(1, 4):
                    var x = base + UInt128(k) * step
                    var y = checked_float_cast[target, .exact](x)
                    assert_equal(y, checked_float_cast[target](x))
                    assert_equal(y, checked_float_cast[target, .saturating](x))
                    if i < 127:
                        assert_equal(
                            -y, checked_float_cast[target, .exact](-Int128(x))
                        )
                    if step > 1:
                        for value in [x - 1, x + 1]:
                            with assert_raises(error=Failure.inexact(0)):
                                _ = checked_float_cast[target, .exact](value)
                            if i < 127:
                                with assert_raises(error=Failure.inexact(0)):
                                    _ = checked_float_cast[target, .exact](
                                        -Int128(value)
                                    )


def test_signed_minima_and_large_unsigned() raises:
    comptime for s in [
        DType.int8,
        DType.int16,
        DType.int32,
        DType.int64,
        DType.int128,
    ]:
        comptime if s.is_integral():
            var low = Scalar[s].min
            assert_equal(
                checked_float_cast[.float32, .exact](low), low.cast[.float32]()
            )
            assert_equal(
                checked_float_cast[.float64, .exact](low), low.cast[.float64]()
            )
    with assert_raises(error=Failure.inexact(0)):
        _ = checked_float_cast[.float64, .exact](UInt128.max)
    with assert_raises(error=Failure.inexact(0)):
        _ = checked_float_cast[.float32, .exact](UInt64.max)
    assert_equal(checked_float_cast[.float64, .exact](UInt128(0)), 0.0)
    assert_equal(
        checked_float_cast[.float32, .exact](UInt128.max << 104),
        Float32.max_finite,
    )


def test_mixed_integer_pairs_and_clipping() raises:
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
                for x in [Scalar[s](0), Scalar[s](11), Scalar[s](45)]:
                    comptime for mode in [
                        FloatCastMode.nearest,
                        FloatCastMode.exact,
                        FloatCastMode.saturating,
                    ]:
                        # Small enough for Int32. macOS cannot cast 128-bit
                        # integers to Float16 directly.
                        assert_equal(
                            checked_float_cast[t, mode](x),
                            x.cast[.int32]().cast[t](),
                        )
    assert_equal(
        checked_float_cast[.float16, .saturating](Int128.min),
        -Float16.max_finite,
    )
    assert_equal(
        checked_float_cast[.float16, .saturating](UInt16.max),
        Float16.max_finite,
    )
    assert_equal(
        checked_float_cast[.float32, .saturating](UInt128.max),
        Float32.max_finite,
    )
    with assert_raises(error=Failure.positive_overflow(0)):
        _ = checked_float_cast[.float16, .exact](UInt16(65505))
    with assert_raises(error=Failure.negative_overflow(0)):
        _ = checked_float_cast[.float16, .exact](Int32(-65505))


def test_exact_subnormal_and_tiny_rounding() raises:
    var tiny = bitcast[.float32](UInt32(1)).cast[.float64]()
    var half = bitcast[.float16](UInt16(1)).cast[.float64]()
    for x in [tiny, -tiny, 3 * tiny]:
        assert_equal(
            checked_float_cast[.float32, .exact](x).cast[.float64](), x
        )
        with assert_raises(error=Failure.inexact(0)):
            _ = checked_float_cast[.float32, .exact](x / 2)
        with assert_raises(error=Failure.inexact(0)):
            _ = checked_float_cast[.float16, .exact](x)
    for x in [half, -half, 3 * half]:
        assert_equal(
            checked_float_cast[.float16, .exact](x).cast[.float64](), x
        )
        with assert_raises(error=Failure.inexact(0)):
            _ = checked_float_cast[.float16, .exact](x / 2)
    assert_equal(
        bitcast[.uint16](checked_float_cast[.float16, .saturating](-tiny)),
        UInt16(1) << 15,
    )
    with assert_raises(error=Failure.inexact(0)):
        _ = checked_float_cast[.float16, .exact](nextafter(Float64(1), 2))


def test_float_mode_matrix() raises:
    comptime for s in [DType.float16, DType.float32, DType.float64]:
        comptime for t in [DType.float16, DType.float32, DType.float64]:
            comptime if s.is_floating_point() and t.is_floating_point():
                comptime for mode in [
                    FloatCastMode.nearest,
                    FloatCastMode.exact,
                    FloatCastMode.saturating,
                ]:
                    var zero = checked_float_cast[t, mode](Scalar[s](-0.0))
                    assert_equal(
                        bitcast[.uint64](zero.cast[.float64]()), UInt64(1) << 63
                    )
                    for bad in [nan[s](), inf[s](), -inf[s]()]:
                        with assert_raises(error=Failure.nonfinite(0)):
                            _ = checked_float_cast[t, mode](bad)
                comptime if DType.max_exponent[s]() > DType.max_exponent[t]():
                    var edge = Scalar[t].max_finite.cast[s]()
                    var over = nextafter(edge, Scalar[s].max_finite)
                    assert_equal(
                        checked_float_cast[t, .exact](edge),
                        Scalar[t].max_finite,
                    )
                    with assert_raises(error=Failure.positive_overflow(0)):
                        _ = checked_float_cast[t, .exact](over)
                    assert_equal(
                        checked_float_cast[t, .saturating](over),
                        Scalar[t].max_finite,
                    )
                    assert_equal(
                        checked_float_cast[t, .saturating](-over),
                        -Scalar[t].max_finite,
                    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
