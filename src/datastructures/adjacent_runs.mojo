"""Owned first representatives and counts of adjacent equivalent records."""

from std.bit import count_trailing_zeros
from std.collections import ImmSpan
from ._lane_mask import _lane_mask


@fieldwise_init
struct AdjacentRun[T: Copyable & Deinitable](Copyable, Movable):
    """First element of a run and its positive length, owned independently."""

    var representative: Self.T
    var count: Int


def adjacent_runs[
    T: Copyable & Deinitable
](data: ImmSpan[T, _], same: Some[def(T, T) -> Bool]) -> List[AdjacentRun[T]]:
    """Copy the first item and length of each maximal run.

    Call same once per adjacent pair in input order. Use an equivalence
    relation for equivalence classes. Keep the input unchanged. Empty
    gives empty. For n inputs and r runs, O(n+1) worst-case work plus
    max(0,n-1) tests and r copies, O(1) scratch and O(r) result storage
    with amortized O(1) append, excluding payload costs.
    """
    var out = List[AdjacentRun[T]]()
    var start = 0
    for i in range(1, len(data)):
        if not same(data[i - 1], data[i]):
            out.append(AdjacentRun[T](data[start].copy(), i - start))
            start = i
    if len(data):
        out.append(AdjacentRun[T](data[start].copy(), len(data) - start))
    return out^


def adjacent_runs[
    T: Copyable & Deinitable & Equatable
](data: ImmSpan[T, _]) -> List[AdjacentRun[T]]:
    """As adjacent_runs with == on neighbors. Each NaN starts a new run."""
    return adjacent_runs(data, lambda x, y: x == y)


def adjacent_runs[
    dtype: DType, //, width: Int
](data: ImmSpan[Scalar[dtype], _]) -> List[AdjacentRun[Scalar[dtype]]]:
    """Group adjacent equal numbers using a power-of-two width in [1,64].

    Borrow without mutation. Preserve the first zero's sign and give
    each NaN its own run. Empty gives empty. O(n+1) worst-case work,
    O(width) scratch and O(r) owned storage for r runs.
    """
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid run width"
    comptime Run = AdjacentRun[Scalar[dtype]]
    var out = List[Run]()
    var start = 0
    var i = 1
    comptime if width > 1:
        var src = data.unsafe_ptr()
        while len(data) - i >= width:
            # SAFETY: i >= 1 and i+width <= n. Both shifted groups
            # address only live input slots at scalar alignment.
            var prev = src.unsafe_load[width=width](i - 1)
            var curr = src.unsafe_load[width=width](i)
            var ends = _lane_mask(~prev.eq(curr))
            while ends:
                var pos = i + Int(count_trailing_zeros(ends))
                out.append(Run(data[start], pos - start))
                start = pos
                ends &= ends - 1
            i += width
    while i < len(data):
        if not (data[i - 1] == data[i]):
            out.append(Run(data[start], i - start))
            start = i
        i += 1
    if len(data):
        out.append(Run(data[start], len(data) - start))
    return out^
