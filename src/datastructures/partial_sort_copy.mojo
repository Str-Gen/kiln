"""Stable bounded smallest-k selection from a single pass or borrowed span."""
from std.bit import log2_floor
from std.collections import ImmSpan
from std.iter import Iterator, StopIteration
from .selection import SelectionError, _order, _select
from .bounds import _ascending


@fieldwise_init
struct _Entry[T: Movable & Deinitable](Movable):
    var value: Self.T
    var ordinal: Int

    @inline(.always)
    def before(
        self, other: Self, less: Some[def(Self.T, Self.T) -> Bool]
    ) -> Bool:
        # Distinct encounter numbers remove the need for a second
        # comparison. Earlier records win ties in either direction.
        if self.ordinal < other.ordinal:
            return not less(other.value, self.value)
        return less(self.value, other.value)

    def take(deinit self) -> Self.T:
        return self.value^


# Selecting among fewer records than this is not worth interrupting a scan.
comptime _Waiting = 32


struct _Best[T: Movable & Deinitable](Movable):
    # Once full, slot bound-1 holds the last of the first bound entries and
    # those after it wait until they are as many, or _Waiting.
    comptime Entry = _Entry[Self.T]
    var kept: List[Self.Entry]
    var bound: Int

    def __init__(out self, k: Int):
        self.kept = List[Self.Entry]()
        self.bound = k

    def admits(
        self, value: Self.T, less: Some[def(Self.T, Self.T) -> Bool]
    ) -> Bool:
        # Later records lose ties, so the cutoff's number is irrelevant.
        return len(self.kept) < self.bound or less(
            value, self.kept[self.bound - 1].value
        )

    def accept(
        mut self,
        var value: Self.T,
        i: Int,
        less: Some[def(Self.T, Self.T) -> Bool],
    ):
        # The caller tests admits first.
        self.kept.append(Self.Entry(value^, i))
        if len(self.kept) == self.bound or (
            len(self.kept) - self.bound == max(self.bound, _Waiting)
        ):
            self._select(less)

    def _select(mut self, less: Some[def(Self.T, Self.T) -> Bool]):
        def before(a: Self.Entry, b: Self.Entry) {less} -> Bool:
            return a.before(b, less)

        var n = len(self.kept)
        _select(Span(self.kept), self.bound - 1, before, 4 * n)
        self.kept.shrink(self.bound)

    def finish(
        deinit self, less: Some[def(Self.T, Self.T) -> Bool]
    ) -> List[Self.T]:
        def before(a: Self.Entry, b: Self.Entry) {less} -> Bool:
            return a.before(b, less)

        if len(self.kept) > self.bound:
            self._select(less)
        var kept = self.kept^
        if len(kept) > 1:
            _order(Span(kept), 2 * log2_floor(len(kept)), before)
        var out = List[Self.T](capacity=len(kept))
        for item in kept^:
            out.append(item^.take())
        return out^


def partial_sort_copy[
    I: Iterator
](
    mut source: I,
    k: Int,
    less: Some[def(I.Element, I.Element) -> Bool],
) raises SelectionError -> List[I.Element] where conforms_to(
    I.Element, Deinitable
):
    """Consume one finite iterator and own the first min(k,n) in sorted order.

    Require n <= Int.max and a strict weak ordering. Preserve encounter
    order for ties, including at the boundary. Reject k<0 and return
    empty at k=0 without advancing. Otherwise read through StopIteration,
    moving retained items and dropping the rest. No retained borrows.
    For h=min(n,k), O(1+n+h log(1+h)) worst-case work and O(h) storage,
    at most k+max(k,32) records, assuming constant-time iteration and element
    operations. Empty gives empty.
    """
    if k < 0:
        raise SelectionError.invalid_count
    if k == 0:
        return List[I.Element]()
    var best = _Best[I.Element](k)
    var i = 0
    while True:
        try:
            var x = source.__next__()
            if best.admits(x, less):
                best.accept(x^, i, less)
            i += 1
        except:
            break
    return best^.finish(less)


def partial_sort_copy[
    I: Iterator
](
    mut source: I,
    k: Int,
) raises SelectionError -> List[
    I.Element
] where conforms_to(I.Element, Deinitable) and conforms_to(
    I.Element, Comparable
):
    """As the iterator overload with ascending order under <."""
    return partial_sort_copy(source, k, _ascending[I.Element])


def _from_span[
    T: Copyable & Deinitable, //, width: Int
](
    values: ImmSpan[T, _], k: Int, less: Some[def(T, T) -> Bool]
) raises SelectionError -> List[T]:
    comptime assert width in (1, 2, 4, 8, 16), "invalid selection width"
    comptime assert width == 1 or T == Int, "vector selection requires Int"
    if k < 0:
        raise SelectionError.invalid_count
    if k == 0:
        return List[T]()
    var best = _Best[T](k)
    var i = 0
    var n = len(values)
    while i < min(n, k):
        best.accept(values[i].copy(), i, less)
        i += 1
    comptime if width > 1:
        var ints = rebind[ImmSpan[Int, values.origin]](values)
        while n - i >= width:
            # SAFETY: a full group remains. Every future cutoff is at
            # most the current one, so a clear lane cannot enter.
            var group = ints.unsafe_ptr().unsafe_load[width=width](i)
            var threshold = rebind[Int](best.kept[k - 1].value)
            var eligible = group.lt(threshold)
            if eligible.reduce_or():
                for j in range(width):
                    if eligible[j] and less(
                        values[i + j], best.kept[k - 1].value
                    ):
                        best.accept(values[i + j].copy(), i + j, less)
            i += width
    while i < n:
        if less(values[i], best.kept[k - 1].value):
            best.accept(values[i].copy(), i, less)
        i += 1
    return best^.finish(less)


def partial_sort_copy[
    T: Copyable & Deinitable
](
    values: ImmSpan[T, _], k: Int, less: Some[def(T, T) -> Bool]
) raises SelectionError -> List[T]:
    """Own a stable sorted prefix under a strict weak ordering.

    As the iterator overload, borrowing values without mutation and
    copying admitted items. Empty input or k=0 yields empty. Reject
    k<0 before reading. For h=min(n,k), O(1+n+h log(1+h)) worst-case work
    and O(h) storage plus element operations. No retained borrows.
    """
    return _from_span[1](values, k, less)


def partial_sort_copy[
    T: Copyable & Deinitable & Comparable, //, *, width: Int = 1
](values: ImmSpan[T, _], k: Int) raises SelectionError -> List[T]:
    """As the span overload with <. Int also accepts widths 2, 4, 8 and 16."""
    return _from_span[width](values, k, _ascending[T])
