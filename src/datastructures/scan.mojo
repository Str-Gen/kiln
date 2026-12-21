"""Ordered prefix scans over borrowed spans."""

from std.collections import ImmSpan
from .monoid import Monoid


def _scan[
    M: Monoid, inclusive: Bool
](values: ImmSpan[M.Value, _], var acc: M.Value) -> List[M.Value]:
    var result = List[M.Value](capacity=len(values))
    for value in values:
        comptime if inclusive:
            acc = M.combine(acc, value)
            result.append(acc.copy())
        else:
            var following = M.combine(acc, value)
            result.append(acc^)
            acc = following^
    return result^


def inclusive_scan[
    M: Monoid
](values: ImmSpan[M.Value, _], initial: M.Value = M.identity()) -> List[
    M.Value
]:
    """Own the left folds of initial and values through each index.

    Empty input gives an empty list. No input mutation or escaping borrows.
    Require valid monoid operations and representable intermediate results.
    O(n+1) time and output, O(1) scratch for constant-cost values.
    """
    return _scan[M, True](values, initial.copy())


def exclusive_scan[
    M: Monoid
](values: ImmSpan[M.Value, _], initial: M.Value = M.identity()) -> List[
    M.Value
]:
    """Own the left folds of initial and values strictly before each index.

    Empty input gives an empty list. No input mutation or escaping borrows.
    Require valid monoid operations and representable results through the final
    combine. O(n+1) time and output, O(1) scratch for constant-cost values.
    """
    return _scan[M, False](values, initial.copy())
