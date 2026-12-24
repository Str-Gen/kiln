"""Short-circuit quantifiers for iterators, borrowed spans and SIMD groups."""

from std.collections import ImmSpan
from std.iter import Iterator, StopIteration
from ._lane_search import _find_lane
from .stable_partition import LanePredicate


def _span_count[
    T: AnyType, //, want: Bool, limit: Int
](values: ImmSpan[T, _], test: Some[def(T) -> Bool]) -> Int:
    var count = 0
    for i in range(len(values)):
        if test(values[i]) == want:
            count += 1
            if count == limit:
                break
    return count


def _pull_count[
    I: Iterator, //, want: Bool, limit: Int
](mut source: I, test: Some[def(I.Element) -> Bool]) -> Int where conforms_to(
    I.Element, Deinitable
):
    var count = 0
    while count < limit:
        try:
            var x = next(source)
            if test(x) == want:
                count += 1
        except StopIteration:
            break
    return count


def _lane_count[
    dtype: DType, P: LanePredicate, //, width: Int, want: Bool, limit: Int
](values: ImmSpan[Scalar[dtype], _], test: P) -> Int:
    comptime assert P.dtype == dtype, "quantifier predicate dtype mismatch"
    comptime assert width in (
        1,
        2,
        4,
        8,
        16,
        32,
        64,
    ), "invalid quantifier width"
    var first = _find_lane[width, want, False, limit == 2](values, test)
    if first == len(values):
        return 0
    comptime if limit == 2:
        var rest = values[first + 1 :]
        if _find_lane[width, want, False, False](rest, test) < len(rest):
            return 2
    return 1


def all_of[
    T: AnyType
](values: ImmSpan[T, _], test: Some[def(T) -> Bool]) -> Bool:
    """Return whether every item matches. Empty gives true.

    Borrow in order through the first failure or the end. No mutation
    or retention. O(k+1) work plus k tests, O(1) scratch.
    """
    return _span_count[False, 1](values, test) == 0


def all_of[
    I: Iterator
](mut source: I, test: Some[def(I.Element) -> Bool]) -> Bool where conforms_to(
    I.Element, Deinitable
):
    """Return whether every item matches. Empty gives true.

    Consume through the first failure or StopIteration. Drop each
    yielded item after testing. No lookahead. O(k+1) work for k items
    plus pulls, tests and drops, O(1) scratch.
    """
    return _pull_count[False, 1](source, test) == 0


def all_of[
    dtype: DType, P: LanePredicate, //, width: Int
](values: ImmSpan[Scalar[dtype], _], test: P) -> Bool:
    """Return whether every item matches. Empty gives true.

    Pure test, power-of-two width 1..64. Borrow without retention.
    Inspect fewer than four widths beyond the first failure.
    O(k+1) work for k lane tests, O(width) scratch.
    """
    return _lane_count[width, False, 1](values, test) == 0


def any_of[
    T: AnyType
](values: ImmSpan[T, _], test: Some[def(T) -> Bool]) -> Bool:
    """Return whether any item matches. Empty gives false.

    Borrow in order through the first match or the end. No mutation
    or retention. O(k+1) work plus k tests, O(1) scratch.
    """
    return _span_count[True, 1](values, test) == 1


def any_of[
    I: Iterator
](mut source: I, test: Some[def(I.Element) -> Bool]) -> Bool where conforms_to(
    I.Element, Deinitable
):
    """Return whether any item matches. Empty gives false.

    Consume through the first match or StopIteration. Drop each
    yielded item after testing. No lookahead. O(k+1) work for k items
    plus pulls, tests and drops, O(1) scratch.
    """
    return _pull_count[True, 1](source, test) == 1


def any_of[
    dtype: DType, P: LanePredicate, //, width: Int
](values: ImmSpan[Scalar[dtype], _], test: P) -> Bool:
    """Return whether any item matches. Empty gives false.

    Pure test, power-of-two width 1..64. Borrow without retention.
    Inspect fewer than four widths beyond the first match.
    O(k+1) work for k lane tests, O(width) scratch.
    """
    return _lane_count[width, True, 1](values, test) == 1


def none_of[
    T: AnyType
](values: ImmSpan[T, _], test: Some[def(T) -> Bool]) -> Bool:
    """Return whether no item matches. Empty gives true.

    Borrow in order through the first match or the end. No mutation
    or retention. O(k+1) work plus k tests, O(1) scratch.
    """
    return _span_count[True, 1](values, test) == 0


def none_of[
    I: Iterator
](mut source: I, test: Some[def(I.Element) -> Bool]) -> Bool where conforms_to(
    I.Element, Deinitable
):
    """Return whether no item matches. Empty gives true.

    Consume through the first match or StopIteration. Drop each
    yielded item after testing. No lookahead. O(k+1) work for k items
    plus pulls, tests and drops, O(1) scratch.
    """
    return _pull_count[True, 1](source, test) == 0


def none_of[
    dtype: DType, P: LanePredicate, //, width: Int
](values: ImmSpan[Scalar[dtype], _], test: P) -> Bool:
    """Return whether no item matches. Empty gives true.

    Pure test, power-of-two width 1..64. Borrow without retention.
    Inspect fewer than four widths beyond the first match.
    O(k+1) work for k lane tests, O(width) scratch.
    """
    return _lane_count[width, True, 1](values, test) == 0


def one_of[
    T: AnyType
](values: ImmSpan[T, _], test: Some[def(T) -> Bool]) -> Bool:
    """Return whether exactly one item matches. Empty gives false.

    Borrow in order through the second match or the end. No mutation
    or retention. O(k+1) work plus k tests, O(1) scratch.
    """
    return _span_count[True, 2](values, test) == 1


def one_of[
    I: Iterator
](mut source: I, test: Some[def(I.Element) -> Bool]) -> Bool where conforms_to(
    I.Element, Deinitable
):
    """Return whether exactly one item matches. Empty gives false.

    Consume through the second match or StopIteration. Drop each
    yielded item after testing. No lookahead. O(k+1) work for k items
    plus pulls, tests and drops, O(1) scratch.
    """
    return _pull_count[True, 2](source, test) == 1


def one_of[
    dtype: DType, P: LanePredicate, //, width: Int
](values: ImmSpan[Scalar[dtype], _], test: P) -> Bool:
    """Return whether exactly one item matches. Empty gives false.

    Pure test, power-of-two width 1..64. Borrow without retention.
    Inspect fewer than four widths beyond the second match.
    O(k+1) work for k lane tests, O(width) scratch.
    """
    return _lane_count[width, True, 2](values, test) == 1
