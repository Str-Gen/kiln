"""Finite-range casts to the three IEEE binary floating formats."""

from std.bit import count_leading_zeros, count_trailing_zeros
from std.collections import ImmSpan
from std.math import isfinite
from std.memory import bitcast
from std.sys import bit_width_of, size_of
from ._lane_mask import _lane_mask
from .numeric_cast import NumericConversionError


enum FloatCastMode(Equatable, ImplicitlyCopyable):
    """Compile-time precision and finite range policy. Reject all nonfinites.

    Nearest accepts in-range rounding, exact rejects it and saturating
    also clips out-of-range values before rounding.
    """

    case nearest
    case exact
    case saturating


def _check_types[source: DType, target: DType]():
    comptime assert target in (
        DType.float16,
        DType.float32,
        DType.float64,
    ), "destination must be Float16, Float32 or Float64"
    comptime if source.is_floating_point():
        comptime assert source in (
            DType.float16,
            DType.float32,
            DType.float64,
        ), "expected Float16, Float32 or Float64"
    else:
        comptime assert source.is_integral() and bit_width_of[source]() in (
            8,
            16,
            32,
            64,
            128,
        ), "expected an 8 to 128 bit signed or unsigned integer"


@inline(.always)
def _outside[
    target: DType, source: DType, w: Int
](x: SIMD[source, w]) -> Tuple[SIMD[.bool, w], SIMD[.bool, w]]:
    # Check only endpoints that the source can cross. A rounded cast
    # could return a finite result even for an out-of-range integer.
    comptime M = SIMD[.bool, w]
    var below = M(fill=False)
    var above = M(fill=False)
    comptime if source.is_floating_point():
        comptime if bit_width_of[target]() < bit_width_of[source]():
            var limit = Scalar[target].max_finite.cast[source]()
            below = x.lt(-limit)
            above = x.gt(limit)
    elif target == DType.float16:
        comptime if bit_width_of[source]() > 16 and source.is_signed():
            below = x.lt(-65504)
        comptime if bit_width_of[source]() - Int(source.is_signed()) >= 16:
            above = x.gt(65504)
    elif target == DType.float32 and source == DType.uint128:
        above = x.gt(Scalar[source].max << 104)
    return below, above


@inline(.always)
def _cast_in_range[
    source: DType, //, target: DType, w: Int
](x: SIMD[source, w]) -> SIMD[target, w]:
    # Every lane is inside the target range. The compiler lowers 128-bit
    # integers to Float16 through runtime calls that macOS lacks. An in-range
    # value fits Int32 exactly, so going through it still rounds once.
    comptime if (
        target == DType.float16
        and source.is_integral()
        and bit_width_of[source]() == 128
    ):
        return x.cast[.int32]().cast[target]()
    else:
        return x.cast[target]()


@inline(.always)
def _lost_precision[
    source: DType, target: DType, w: Int
](x: SIMD[source, w], y: SIMD[target, w]) -> SIMD[.bool, w]:
    # Only called with finite inputs inside the target range.
    comptime bits = bit_width_of[source]()
    comptime precision = DType.mantissa_width[target]() + 1
    comptime if source.is_floating_point():
        comptime if bits > bit_width_of[target]():
            return y.cast[source]().ne(x)
    elif bits - Int(source.is_signed()) > precision:
        # The bit pattern of a signed minimum is its unsigned
        # magnitude as well. Modular negation covers this case.
        var m = x
        comptime if source.is_signed():
            m = x.lt(0).select(-x, x)
        var unused = count_leading_zeros(m) + count_trailing_zeros(m)
        return unused.lt(SIMD[source, w](Scalar[source](bits - precision)))
    return SIMD[.bool, w](fill=False)


def checked_float_cast[
    source: DType, //, target: DType, mode: FloatCastMode = .nearest
](value: Scalar[source]) raises NumericConversionError -> Scalar[target]:
    """Convert a finite scalar to Float16, Float32 or Float64.

    Accept any of those formats or an 8 to 128 bit signed or unsigned
    integer. Reject NaN and infinity with nonfinite(0). Preserve signed
    zero. Clip finite overflow for .saturating, otherwise report
    directional overflow at index zero. Round in range to nearest,
    ties to even. For .exact raise inexact(0) if rounding would
    change the value, including underflow to zero. Return a new
    scalar in O(1) work and space. No mutation.
    """
    _check_types[source, target]()
    comptime if source.is_floating_point():
        if not isfinite(value):
            raise NumericConversionError.nonfinite(0)
    var below, above = _outside[target, source, 1](value)
    if below:
        comptime if mode == FloatCastMode.saturating:
            return -Scalar[target].max_finite
        raise NumericConversionError.negative_overflow(0)
    if above:
        comptime if mode == FloatCastMode.saturating:
            return Scalar[target].max_finite
        raise NumericConversionError.positive_overflow(0)
    var y = _cast_in_range[target, 1](value)
    comptime if mode == FloatCastMode.exact:
        if _lost_precision[source, target, 1](value, y):
            raise NumericConversionError.inexact(0)
    return y


@fieldwise_init
struct FloatCastLanes[dtype: DType, width: Int, mode: FloatCastMode = .nearest](
    ImplicitlyCopyable
):
    """Owned floating results and disjoint active-lane classifications.

    Inactive lanes have positive zero and no flags. Rejected lanes
    have positive zero. The flags describe the input independently of
    whether the policy allows rounding or saturation.
    """

    var values: SIMD[Self.dtype, Self.width]
    var below: SIMD[.bool, Self.width]
    var above: SIMD[.bool, Self.width]
    var nonfinite: SIMD[.bool, Self.width]
    var inexact: SIMD[.bool, Self.width]

    @inline(.always)
    def errors(self) -> SIMD[.bool, Self.width]:
        """Return the rejected lanes as an independent O(width) mask."""
        comptime if Self.mode == FloatCastMode.saturating:
            return self.nonfinite
        elif Self.mode == FloatCastMode.exact:
            return self.below | self.above | self.nonfinite | self.inexact
        else:
            return self.below | self.above | self.nonfinite

    @inline(.always)
    def _check(self, offset: Int) raises NumericConversionError:
        var failed = self.errors()
        if failed.reduce_or():
            var j = Int(count_trailing_zeros(_lane_mask(failed)))
            if self.nonfinite[j]:
                raise NumericConversionError.nonfinite(offset + j)
            if self.below[j]:
                raise NumericConversionError.negative_overflow(offset + j)
            if self.above[j]:
                raise NumericConversionError.positive_overflow(offset + j)
            raise NumericConversionError.inexact(offset + j)


@inline(.always)
def _to_half[w: Int](x: SIMD[.float64, w]) -> SIMD[.float16, w]:
    # All inputs are finite and in half range. Keep 23 fraction bits,
    # jamming every discarded one into the last retained bit. Every
    # binary16 midpoint is an even binary32, so this preserves the
    # side of every midpoint, including the zero/subnormal boundary.
    comptime U = SIMD[.uint64, w]
    var odd = U(1 << 29)
    var low = odd - 1
    var u = bitcast[.uint64](x)
    var shortened = (u & ~low) | (u & low).ne(0).select(odd, U(0))
    return bitcast[.float64](shortened).cast[.float32]().cast[.float16]()


@inline(.always)
def float_cast_lanes[
    source: DType,
    width: SIMDLength,
    //,
    target: DType,
    mode: FloatCastMode = .nearest,
](
    values: SIMD[source, width],
    active: SIMD[.bool, width] = SIMD[.bool, width](fill=True),
) -> FloatCastLanes[target, width, mode]:
    """Apply checked_float_cast independently to the active lanes.

    Return owned results and flags instead of raising. Allow widths
    1, 2, 4, 8 and 16. Inactive and rejected positions have value
    zero. O(width) work and space. No mutation.
    """
    comptime assert Int(width) in (
        1,
        2,
        4,
        8,
        16,
    ), "invalid floating cast width"
    _check_types[source, target]()
    comptime T = SIMD[target, width]
    var live = active & isfinite(values)
    var lo, hi = _outside[target, source, width](values)
    var below = live & lo
    var above = live & hi
    var valid = live & ~(lo | hi)
    var clean = valid.select(values, SIMD[source, width](0))
    var y: T
    comptime if source == DType.float64 and target == DType.float16 and width > 1:
        y = _to_half[width](clean.cast[.float64]()).cast[target]()
    else:
        y = _cast_in_range[target, width](clean)
    var loss = _lost_precision[source, target, width](clean, y)
    comptime if mode == FloatCastMode.exact:
        y = loss.select(T(0), y)
    elif mode == FloatCastMode.saturating:
        var limit = T(Scalar[target].max_finite)
        y = below.select(-limit, above.select(limit, y))
    return {y, below, above, active & ~live, loss}


def checked_float_cast_many[
    source: DType,
    //,
    target: DType,
    width: Int = 1,
    mode: FloatCastMode = .nearest,
](values: ImmSpan[Scalar[source], _]) raises NumericConversionError -> List[
    Scalar[target]
]:
    """Convert a borrowed span into an owned list under checked_float_cast.

    Same types and widths as float_cast_lanes. Empty input yields an
    empty list. Reject byte size overflow first, then the earliest
    rejected input index. No mutation or partial output on error.
    O(n+1) work and output space, O(width) scratch.
    """
    comptime assert width in (1, 2, 4, 8, 16), "invalid floating cast width"
    _check_types[source, target]()
    comptime T = Scalar[target]
    var n = len(values)
    if n > Int.max // size_of[T]():
        raise NumericConversionError.size_overflow()
    if not n:
        return List[T]()
    comptime if width > 1:
        if n < width:
            return checked_float_cast_many[target, 1, mode](values)
    var src = values.unsafe_ptr()
    comptime magnitude = bit_width_of[source]() - Int(source.is_signed())
    comptime if source.is_integral() and magnitude < DType.max_exponent[
        target
    ]() and (
        mode != FloatCastMode.exact
        or magnitude <= DType.mantissa_width[target]() + 1
    ):
        # SAFETY: the entire integer domain fits, and when required
        # every input is exact. No operation can throw after allocation.
        var outp = List[T](unsafe_uninit_length=n)
        var dst = outp.unsafe_ptr()
        var i = 0
        comptime for w in [width, 1]:
            while n - i >= w:
                var x = src.unsafe_load[width=w](i)
                dst.unsafe_store[width=w](i, x.cast[target]())
                i += w
        return outp^
    # Reject an invalid first group without allocating an output.
    # SAFETY: n >= width here. Only element alignment is required.
    var first = float_cast_lanes[target, mode](src.unsafe_load[width=width](0))
    first._check(0)
    var result = List[T](length=n, fill=0)
    var dst = result.unsafe_ptr()
    dst.unsafe_store[width=width](0, first.values)
    var i = width
    comptime for w in [width, 1]:
        while n - i >= w:
            # SAFETY: both spans remain alive and contain w elements
            # from i. No alignment beyond element alignment is needed.
            var x = src.unsafe_load[width=w](i)
            var y = float_cast_lanes[target, mode](x)
            y._check(i)
            dst.unsafe_store[width=w](i, y.values)
            i += w
    return result^
