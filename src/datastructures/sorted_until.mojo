"""Longest ordered prefix under an adjacent comparison."""

from std.collections import ImmSpan
from ._lane_search import _group_search


def sorted_until[
    T: AnyType, //, strict: Bool = False, descending: Bool = False
](values: ImmSpan[T, _], less: Some[def(T, T) -> Bool]) -> Int:
    """Return the first bad right endpoint, or n for an ordered span.

    Strict requires less(previous, current), otherwise reject
    less(current, previous). Descending exchanges the arguments.
    Supply a strict weak order to infer global ordering. Borrow without
    mutation or retention. Empty gives zero, singleton gives one.
    Visit adjacent pairs in order through the first violation.
    O(k+1) work plus k comparisons, O(1) scratch.
    """
    for i in range(1, len(values)):
        comptime if strict != descending:
            if less(values[i - 1], values[i]) != strict:
                return i
        else:
            if less(values[i], values[i - 1]) != strict:
                return i
    return len(values)


def sorted_until[
    T: Comparable, //, strict: Bool = False, descending: Bool = False
](values: ImmSpan[T, _]) -> Int:
    """As sorted_until with <. Empty gives zero. NaNs are unordered,
    so adjacent pairs with a NaN pass only in non-strict mode.
    """
    return sorted_until[strict, descending](values, lambda x, y: x < y)


@inline(.always)
def _violations[
    dtype: DType, w: SIMDLength, //, strict: Bool, descending: Bool
](left: SIMD[dtype, w], right: SIMD[dtype, w]) -> SIMD[.bool, w]:
    comptime if strict != descending:
        comptime if strict:
            return ~left.lt(right)
        else:
            return left.lt(right)
    else:
        comptime if strict:
            return ~right.lt(left)
        else:
            return right.lt(left)


def sorted_until[
    dtype: DType, //, width: Int, strict: Bool = False, descending: Bool = False
](values: ImmSpan[Scalar[dtype], _]) -> Int:
    """As sorted_until with < over power-of-two groups of 1..64 numbers.

    Return the first bad right endpoint, or n including zero on empty.
    NaN pairs pass only in non-strict mode. Borrow without mutation
    or retention. Read fewer than four groups past a violation.
    O(k+1) work for k inspected pairs and O(width) scratch.
    """
    comptime assert width in (
        1,
        2,
        4,
        8,
        16,
        32,
        64,
    ), "invalid sorted prefix width"
    comptime if width > 1:
        if len(values) > width:
            var src = values.unsafe_ptr()

            def block(k: Int) {src} -> SIMD[.bool, width]:
                # SAFETY: k is in [0,n-1-width]. Both shifted
                # groups are live, including at a seam.
                var left = src.unsafe_load[width=width](k)
                var right = src.unsafe_load[width=width](k + 1)
                return _violations[strict, descending](left, right)

            return 1 + _group_search[width, False](len(values) - 1, block)
    var i = 1
    while i < len(values):
        if _violations[strict, descending](values[i - 1], values[i]):
            return i
        i += 1
    return len(values)
