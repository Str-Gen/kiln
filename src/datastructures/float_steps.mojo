"""Steps and distances on the finite binary64 number line."""

from std.collections import ImmSpan
from std.math import isfinite
from std.memory import bitcast
from std.sys import size_of
from ._probability import _load_tail
from ._special import (
    SpecialFunctionError,
    _special_blocks,
    _special_values,
    _special_width,
)


comptime _MAX_RANK = Int128(0x7FEFFFFFFFFFFFFF)


@inline(.always)
def _rank[w: Int](x: SIMD[.float64, w]) -> SIMD[.int64, w]:
    var bits = bitcast[.int64](x)
    var magnitude = bits & Int64.max
    return bits.lt(0).select(-magnitude, magnitude)


def _advance[
    w: Int
](
    x: SIMD[.float64, w], steps: SIMD[.int128, w], base: Int
) raises SpecialFunctionError -> SIMD[.float64, w]:
    var source = _rank[w](x).cast[.int128]()
    var limit = SIMD[.int128, w](_MAX_RANK)
    var finite = isfinite(x)
    # Check before adding. A jump can be Int128.min or Int128.max.
    var valid = steps.ge(-limit - source) & steps.le(limit - source)
    if not (finite & valid).reduce_and():
        for j in range(w):
            if not finite[j]:
                raise SpecialFunctionError.nonfinite_argument(base + j)
            if not valid[j]:
                raise SpecialFunctionError.overflow(base + j)
    var target = (source + steps).cast[.int64]()
    var negative = target.lt(0) | (target.eq(0) & bitcast[.int64](x).lt(0))
    var magnitude = abs(target)
    return bitcast[.float64](negative.select(magnitude | Int64.min, magnitude))


def float_advance(
    x: Float64, steps: Int128
) raises SpecialFunctionError -> Float64:
    """Move a finite x by signed steps in O(1), rejecting endpoint overflow.

    Zeros share one rank. On reaching zero, preserve the source sign.
    """
    return _advance[1](x, steps, 0)


def float_advance_many[
    width: Int = 1
](
    values: ImmSpan[Float64, _], steps: Int128
) raises SpecialFunctionError -> List[Float64]:
    """Shift all finite values by a common count, raising at the first error.

    Borrow the input and return an owned list, empty for empty input.
    O(1+n) time and output space, O(1) scratch for width 1, 2, 4 or 8.
    """

    def apply(
        x: SIMD[.float64, width], i: Int
    ) raises SpecialFunctionError {steps} -> SIMD[.float64, width]:
        return _advance[width](x, SIMD[.int128, width](steps), i)

    return _special_values[width](values, apply)


def float_advance_many[
    width: Int = 1
](
    values: ImmSpan[Float64, _], steps: ImmSpan[Int128, _]
) raises SpecialFunctionError -> List[Float64]:
    """Shift by corresponding counts, checking equal lengths before values.

    Return a fresh list or raise at the first invalid pair. Empty spans
    give an empty list. O(1+n) time and output space, O(1) scratch.
    """
    if len(steps) != len(values):
        raise SpecialFunctionError.length_mismatch()

    def apply(
        x: SIMD[.float64, width], i: Int
    ) raises SpecialFunctionError {steps} -> SIMD[.float64, width]:
        return _advance[width](x, _load_tail[width, .int128](steps, i), i)

    return _special_values[width](values, apply)


def _distance[
    w: Int
](
    a: SIMD[.float64, w], b: SIMD[.float64, w], base: Int
) raises SpecialFunctionError -> SIMD[.int128, w]:
    var valid = isfinite(a) & isfinite(b)
    if not valid.reduce_and():
        for j in range(w):
            if not valid[j]:
                raise SpecialFunctionError.nonfinite_argument(base + j)
    return _rank[w](b).cast[.int128]() - _rank[w](a).cast[.int128]()


def float_distance(
    a: Float64, b: Float64
) raises SpecialFunctionError -> Int128:
    """Count signed steps from finite a to finite b exactly in O(1).

    Positive means increasing. The two zeros are zero steps apart.
    """
    return _distance[1](a, b, 0)


def float_distance_many[
    width: Int = 1
](
    a: ImmSpan[Float64, _], b: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Int128]:
    """Count exact steps from a to b per pair. Equal lengths are required.

    Reject unaddressable output before checking finite elements in order.
    Borrow both spans and return a new list, empty for empty inputs.
    O(1+n) time and output space, O(1) scratch for width 1, 2, 4 or 8.
    """
    _special_width[width]()
    if len(a) != len(b):
        raise SpecialFunctionError.length_mismatch()
    comptime limit = Int.max // size_of[Int128]()
    if len(a) > limit:
        raise SpecialFunctionError.overflow(limit)

    def apply(
        x: SIMD[.float64, width], i: Int
    ) raises SpecialFunctionError {b} -> SIMD[.int128, width]:
        return _distance[width](x, _load_tail[width](b, i), i)

    return _special_blocks[width, .int128](a, apply)


def _spacing[
    w: Int
](x: SIMD[.float64, w], base: Int) raises SpecialFunctionError -> SIMD[
    .float64, w
]:
    comptime V = SIMD[.int64, w]
    var e = (bitcast[.int64](x) >> 52) & 2047
    var invalid = e.eq(2047)
    if invalid.reduce_or():
        for j in range(w):
            if invalid[j]:
                raise SpecialFunctionError.nonfinite_argument(base + j)
    # Even discarded lanes must use a shift count in range.
    var normal = e.gt(52)
    var shift = (e.gt(0) & e.le(52)).select(e - 1, V(0))
    var bits = (normal.select(e, V(52)) - 52) << 52
    return bitcast[.float64](normal.select(bits, V(1) << shift))


def float_spacing(x: Float64) raises SpecialFunctionError -> Float64:
    """Return one ULP at finite |x| in O(1), including zero and max finite."""
    return _spacing[1](x, 0)


def float_spacing_many[
    width: Int = 1
](values: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Return owned ULPs in order, rejecting the first nonfinite value.

    Borrow the input. Empty input gives an empty list. O(1+n) time and
    result storage, O(1) scratch for width 1, 2, 4 or 8.
    """
    return _special_values[width](values, _spacing[width])
