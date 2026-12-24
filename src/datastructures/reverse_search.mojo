"""Last matching or nonmatching positions without reversing the input."""

from std.collections import ImmSpan
from ._lane_search import _find_lane
from .stable_partition import LanePredicate


@fieldwise_init
struct _Equals[d: DType](LanePredicate):
    comptime dtype = Self.d
    var value: Scalar[Self.d]

    def matches[width: Int](self, x: SIMD[Self.d, width]) -> SIMD[.bool, width]:
        return x.eq(self.value)


def _reverse[
    T: AnyType, //, want: Bool
](values: ImmSpan[T, _], test: Some[def(T) -> Bool]) -> Int:
    for i in range(len(values) - 1, -1, -1):
        if test(values[i]) == want:
            return i
    return len(values)


def _reverse_lanes[
    dtype: DType, P: LanePredicate, //, width: Int, want: Bool
](values: ImmSpan[Scalar[dtype], _], test: P) -> Int:
    comptime assert P.dtype == dtype, "reverse search predicate dtype mismatch"
    comptime assert width in (
        1,
        2,
        4,
        8,
        16,
        32,
        64,
    ), "invalid reverse search width"
    return _find_lane[width, want, True](values, test)


def find_last[T: Equatable](values: ImmSpan[T, _], target: T) -> Int:
    """Last index equal to target by ==, or n if absent. Empty gives zero.

    Borrow without mutation or retention. Compare from the end through
    the first hit. O(k+1) work plus k comparisons, O(1) scratch.
    """

    def equal(x: T) {target} -> Bool:
        return x == target

    return _reverse[True](values, equal)


def find_last[
    dtype: DType, //, width: Int
](values: ImmSpan[Scalar[dtype], _], target: Scalar[dtype]) -> Int:
    """As find_last using power-of-two groups of 1..64 numbers.

    No match gives n, including zero on empty input. Read fewer than
    four groups earlier than the answer, without mutation or retention.
    O(k+1) work for k inspected lanes and O(width) scratch.
    """
    return _reverse_lanes[width, True](values, _Equals[dtype](target))


def find_last_if[
    T: AnyType
](values: ImmSpan[T, _], test: Some[def(T) -> Bool]) -> Int:
    """Last index where test holds, or n if absent. Empty gives zero.

    Borrow without mutation or retention. Test in reverse through the
    first hit. O(k+1) work plus k tests, O(1) scratch.
    """
    return _reverse[True](values, test)


def find_last_if[
    dtype: DType, P: LanePredicate, //, width: Int
](values: ImmSpan[Scalar[dtype], _], test: P) -> Int:
    """Last index where the independent lane test holds, or n.

    Empty gives zero. Borrow without mutation or retention. Use reverse
    power-of-two groups of 1..64 numbers. Read fewer than four groups
    earlier than the answer. O(k+1) work for k lanes, O(width) scratch.
    """
    return _reverse_lanes[width, True](values, test)


def find_last_not[T: Equatable](values: ImmSpan[T, _], target: T) -> Int:
    """Last index unequal to target by ==, or n if absent. Empty gives zero.

    Borrow without mutation or retention. Compare from the end through
    the first hit. O(k+1) work plus k comparisons, O(1) scratch.
    """

    def equal(x: T) {target} -> Bool:
        return x == target

    return _reverse[False](values, equal)


def find_last_not[
    dtype: DType, //, width: Int
](values: ImmSpan[Scalar[dtype], _], target: Scalar[dtype]) -> Int:
    """As find_last_not using power-of-two groups of 1..64 numbers.

    No match gives n, including zero on empty input. Read fewer than
    four groups earlier than the answer, without mutation or retention.
    O(k+1) work for k inspected lanes and O(width) scratch.
    """
    return _reverse_lanes[width, False](values, _Equals[dtype](target))


def find_last_if_not[
    T: AnyType
](values: ImmSpan[T, _], test: Some[def(T) -> Bool]) -> Int:
    """Last index where test fails, or n if absent. Empty gives zero.

    Borrow without mutation or retention. Test in reverse through the
    first hit. O(k+1) work plus k tests, O(1) scratch.
    """
    return _reverse[False](values, test)


def find_last_if_not[
    dtype: DType, P: LanePredicate, //, width: Int
](values: ImmSpan[Scalar[dtype], _], test: P) -> Int:
    """Last index where the independent lane test fails, or n.

    Empty gives zero. Borrow without mutation or retention. Use reverse
    power-of-two groups of 1..64 numbers. Read fewer than four groups
    earlier than the answer. O(k+1) work for k lanes, O(width) scratch.
    """
    return _reverse_lanes[width, False](values, test)
