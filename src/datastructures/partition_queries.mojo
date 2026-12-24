"""Binary lookup on known partitions and linear prefix validation."""

from std.bit import count_trailing_zeros
from std.collections import ImmSpan
from ._lane_mask import _lane_mask
from ._lane_search import _find_lane
from .bounds import _bound_index
from .stable_partition import LanePredicate


def partition_point[
    T: AnyType
](values: ImmSpan[T, _], test: Some[def(T) -> Bool]) -> Int:
    """First false index, or n if all true. Empty gives zero.

    Require true values followed by false values. No validation.
    Borrow without mutation or retention. O(log(n+1)) tests and
    O(1) scratch.
    """
    return _bound_index(values, True, lambda x, _probe {test}: test(x))


def partition_point[
    dtype: DType, P: LanePredicate, //, width: Int
](values: ImmSpan[Scalar[dtype], _], test: P) -> Int:
    """First false index under a pure lane test, or n. Empty gives zero.

    Require true then false, without validation. Power-of-two width
    in 1..64. At most O(log(n+1)) scalar probes and one full group.
    O(1+log(n+1)+min(n,width)) work, O(width) scratch. No mutation
    or retained references.
    """
    comptime assert P.dtype == dtype, "partition query predicate dtype mismatch"
    comptime assert width in (
        1,
        2,
        4,
        8,
        16,
        32,
        64,
    ), "invalid partition query width"

    def matches(x: Scalar[dtype]) {test} -> Bool:
        return Bool(test.matches[1](rebind[Scalar[P.dtype]](x)))

    comptime if width == 1:
        return partition_point(values, matches)
    else:
        var n = len(values)
        if n < width:
            return partition_point(values, matches)
        if not matches(values[0]):
            return 0
        if matches(values[n - 1]):
            return n
        var lo = 0
        var hi = n
        while hi - lo > width:
            # The boundary belongs to the closed interval [lo, hi].
            var mid = lo + (hi - lo) // 2
            if matches(values[mid]):
                lo = mid + 1
            else:
                hi = mid
        # A group clipped at the right edge can extend left of lo.
        # Those positions are known true, so the first zero is unchanged.
        var start = min(lo, n - width)
        # SAFETY: n >= width and 0 <= start <= n - width.
        var x = values.unsafe_ptr().unsafe_load[width=width](start)
        var hit = test.matches[width](rebind[SIMD[P.dtype, width]](x))
        var fail = _lane_mask(~hit)
        if fail:
            return start + Int(count_trailing_zeros(fail))
        return start + width


def partitioned_until[
    T: AnyType
](values: ImmSpan[T, _], test: Some[def(T) -> Bool]) -> Int:
    """Length of the longest prefix with all matches before all failures.

    Test through the first match after a failure, returning its index.
    Otherwise return n, including zero on empty input. Borrow in order
    without mutation or retention. O(k+1) work plus k tests, O(1) scratch.
    """
    var failed = False
    for i in range(len(values)):
        if test(values[i]):
            if failed:
                return i
        else:
            failed = True
    return len(values)


def partitioned_until[
    dtype: DType, P: LanePredicate, //, width: Int
](values: ImmSpan[Scalar[dtype], _], test: P) -> Int:
    """First match after a failure, or n. Empty gives zero.

    Borrow in order without mutation or retention. Use independent
    power-of-two groups of 1..64 lanes. Read fewer than four groups
    past a violation. O(k+1) work for k lane tests, O(width) scratch.
    """
    comptime assert P.dtype == dtype, "partition query predicate dtype mismatch"
    comptime assert width in (
        1,
        2,
        4,
        8,
        16,
        32,
        64,
    ), "invalid partition query width"
    # Find the first rejection, then the first later match.
    var split = _find_lane[width, False](values, test)
    if split == len(values):
        return split
    var rest = values[split + 1 :]
    return split + 1 + _find_lane[width, True](rest, test)
