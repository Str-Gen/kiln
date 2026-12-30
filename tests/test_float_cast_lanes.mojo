"""Active mask and unaligned span checks against independent scalar calls."""

from std.math import nan, inf, nextafter
from std.memory import bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    checked_float_cast,
    checked_float_cast_many,
    FloatCastLanes,
    FloatCastMode,
    float_cast_lanes,
    NumericConversionError as Failure,
)


def _group[
    t: DType, s: DType, w: Int
](values: SIMD[s, w], mask: SIMD[.bool, w]) raises:
    comptime for mode in [
        FloatCastMode.nearest,
        FloatCastMode.exact,
        FloatCastMode.saturating,
    ]:
        var y: FloatCastLanes[t, w, mode] = float_cast_lanes[t, mode](
            values, mask
        )
        var errors = y.errors()
        for i in range(w):
            var x = values[i]
            var failed = False
            var expected = Scalar[t](0)
            var lo = False
            var hi = False
            var bad = False
            var inexact = False
            if mask[i]:
                try:
                    _ = checked_float_cast[t, .exact](x)
                except e:
                    lo = e == Failure.negative_overflow(0)
                    hi = e == Failure.positive_overflow(0)
                    bad = e == Failure.nonfinite(0)
                    inexact = e == Failure.inexact(0)
                try:
                    expected = checked_float_cast[t, mode](x)
                except:
                    failed = True
            assert_equal(y.below[i], lo)
            assert_equal(y.above[i], hi)
            assert_equal(y.nonfinite[i], bad)
            assert_equal(y.inexact[i], inexact)
            assert_equal(errors[i], failed)
            assert_equal(
                bitcast[.uint64](y.values[i].cast[.float64]()),
                bitcast[.uint64](expected.cast[.float64]()),
            )


def test_mask_holes_and_every_half_tie_side() raises:
    var tie = Float64(1.00048828125)
    var data: List[Float64] = [
        -0.0,
        0.0,
        1.25,
        -65505,
        65505,
        0.1,
        inf[.float64](),
        -inf[.float64](),
        nan[.float64](),
        bitcast[.float64](UInt64(1)),
        Float64.max_finite,
        nextafter(tie, 0),
        tie,
        nextafter(tie, 2),
        -4.25,
        65504,
    ]
    comptime for w in [1, 2, 4, 8, 16]:
        for offset in range(16):
            var x = SIMD[.float64, w](0)
            var active = SIMD[.bool, w](fill=False)
            for i in range(w):
                x[i] = data[(i + offset) % 16]
                active[i] = (offset + 3 * i) % 5 != 1
            _group[.float16, .float64, w](x, active)
            _group[.float32, .float64, w](x, active)
            _group[.float16, .float64, w](x, SIMD[.bool, w](fill=False))


def test_integer_extremes_and_rounded_powers() raises:
    var hi = UInt128.max << 104
    var u = SIMD[.uint128, 8](
        0,
        1,
        hi - 1,
        hi,
        hi + 1,
        UInt128.max,
        (UInt128(1) << 127) + (UInt128(1) << 103) + 1,
        17,
    )
    _group[.float32, .uint128, 8](u, SIMD[.bool, 8](fill=True))
    var s = SIMD[.int128, 4](Int128.min, Int128.max, -7, 0)
    _group[.float64, .int128, 4](s, SIMD[.bool, 4](fill=True))
    var a = SIMD[.int32, 8](-65505, -65504, 1023, 2049, 2072, 0, 65504, 65505)
    _group[.float16, .int32, 8](a, SIMD[.bool, 8](fill=True))
    var b = SIMD[.uint64, 4](
        UInt64.max, 0, 1, (UInt64(1) << 63) + (UInt64(1) << 39) + 1
    )
    _group[.float32, .uint64, 4](b, SIMD[.bool, 4](fill=True))


def test_half_sources_and_default_mask() raises:
    var half = SIMD[.float16, 8](0, -0.0, 2.25, 65504, -65504, 3, 4, 5)
    half[6] = bitcast[.float16](UInt16(0x7C00))
    half[7] = bitcast[.float16](UInt16(0x7D12))
    _group[.float64, .float16, 8](half, SIMD[.bool, 8](fill=True))
    var x = float_cast_lanes[.float32](half)
    for i in range(8):
        assert_equal(x.errors()[i], i >= 6)
        assert_equal(x.nonfinite[i], i >= 6)
    var f = SIMD[.float32, 4](1.5, -0.0, 0.1, 65536)
    _group[.float16, .float32, 4](f, SIMD[.bool, 4](fill=True))


def test_offset_spans_and_remainders() raises:
    comptime for w in [1, 2, 4, 8, 16, simd_width_of[Float64]()]:
        var a = List[Float64]()
        var b = List[Int64]()
        for i in range(38):
            a.append(Float64(i - 19) / 10)
            b.append((Int64(1) << 52) + Int64(i))
        for n in range(36):
            var x = checked_float_cast_many[.float32, w](a[1 : 1 + n])
            var y = checked_float_cast_many[.float64, w, .exact](b[1 : 1 + n])
            assert_equal(len(x), n)
            assert_equal(len(y), n)
            for j in range(n):
                assert_equal(x[j], a[j + 1].cast[.float32]())
                assert_equal(y[j], b[j + 1].cast[.float64]())
            if n:
                var save = a[n]
                a[n] = 123
                assert_equal(x[n - 1], save.cast[.float32]())
                a[n] = save


def test_first_error_index_in_each_position() raises:
    comptime for w in [1, 2, 4, 8, 16]:
        for i in range(35):
            var x = List[Float64](length=39, fill=1)
            x[1 + i] = 0.1
            x[2 + i] = 65505
            x[3 + i] = -65505
            x[4 + i] = nan[.float64]()
            with assert_raises(error=Failure.inexact(i)):
                _ = checked_float_cast_many[.float16, w, .exact](x[1:])
            with assert_raises(error=Failure.positive_overflow(i + 1)):
                _ = checked_float_cast_many[.float16, w](x[1:])
            with assert_raises(error=Failure.nonfinite(i + 3)):
                _ = checked_float_cast_many[.float16, w, .saturating](x[1:])
            x[2 + i] = 0
            with assert_raises(error=Failure.negative_overflow(i + 2)):
                _ = checked_float_cast_many[.float16, w](x[1:])
            var z = checked_float_cast_many[.float16, w, .saturating](
                x[1 : 4 + i]
            )
            assert_equal(z[i + 2], -Float16.max_finite)
            assert_equal(x[3 + i], -65505.0)


def test_all_half_rounding_boundaries_in_vectors() raises:
    for word in range(0x7BFF):
        var a = bitcast[.float16](UInt16(word)).cast[.float64]()
        var b = bitcast[.float16](UInt16(word + 1)).cast[.float64]()
        var m = (a + b) / 2
        var left = nextafter(m, a)
        var right = nextafter(m, b)
        var v = SIMD[.float64, 8](left, m, right, a, -left, -m, -right, -b)
        var y = float_cast_lanes[.float16](v)
        for i in range(8):
            var x = checked_float_cast[.float16](v[i])
            assert_equal(bitcast[.uint16](y.values[i]), bitcast[.uint16](x))
            assert_equal(y.inexact[i], i % 4 != 3)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
