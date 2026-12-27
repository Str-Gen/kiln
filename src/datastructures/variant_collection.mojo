"""A closed set of typed, contiguous segments with static dispatch."""

from std.collections import Span
from std.traits import is_trivially_copyable, is_trivially_deinitable


trait _SegmentOperation:
    comptime Element: Movable & Deinitable
    comptime Result: Movable & Deinitable

    def apply(self, value: Self.Element) -> Self.Result:
        ...


@fieldwise_init
struct _SegmentCallback[
    T: Movable & Deinitable, R: Movable & Deinitable, F: def(T) -> R
](Movable, _SegmentOperation):
    comptime Element = Self.T
    comptime Result = Self.R
    var _fn: Self.F

    @inline(.always)
    def apply(self, value: Self.Element) -> Self.Result:
        return self._fn(value)


def on_segment[
    T: Movable & Deinitable, R: Movable & Deinitable, //, F: def(T) -> R
](var function: F) -> _SegmentCallback[T, R, F]:
    """Own a typed visitor or predicate for a particular segment."""
    return {function^}


struct VariantCollection[*Ts: Movable & Deinitable](
    Copyable where Ts.all_conforms_to[Copyable](), Movable, Sized
):
    """Own one list per declared alternative, ordered by insertion within it.

    Use a compile-time segment number to select a concrete type. Repeated
    types name distinct segments. No global insertion order is retained.
    """

    comptime _Column[
        T: Movable & Deinitable
    ]: Movable & Deinitable & Defaultable = List[T]
    comptime _Columns = Tuple[*Self.Ts.Map[Self._Column]()]
    var _parts: Self._Columns

    def __init__(out self):
        """Start with no values in any segment."""
        comptime assert (
            Self.Ts.length > 0
        ), "a collection requires an alternative"
        self._parts = Self._Columns()

    @inline(.always)
    def _column[i: Int](ref self) -> ref[self] List[Self.Ts[i]]:
        # Map materializes one List per alternative. Make its element
        # type visible to the generic body before pack specialization.
        return rebind[List[Self.Ts[i]]](self._parts[i])

    def __init__(
        out self, *, copy: Self
    ) where Self.Ts.all_conforms_to[Copyable]():
        """Copy each segment independently when all alternatives support it."""
        self = Self()
        comptime for i in range(Self.Ts.length):
            comptime assert conforms_to(Self.Ts[i], Copyable)
            self._column[i]() = copy._column[i]().copy()

    def __len__(self) -> Int:
        """Sum the sizes in O(number of alternatives) time."""
        var total = 0
        comptime for i in range(Self.Ts.length):
            total += len(self._column[i]())
        return total

    def count[i: Int](self) -> Int:
        """Return the size of one segment in O(1)."""
        return len(self._column[i]())

    def append[i: Int](mut self, var value: Self.Ts[i]):
        """Move one value into segment i in amortized constant time."""
        self._column[i]().append(value^)

    def clear(mut self):
        """Destroy every value and retain segment capacities."""
        comptime for i in range(Self.Ts.length):
            self._column[i]().clear()

    def segment[
        i: Int
    ](ref self) -> Span[Self.Ts[i], origin_of(self._column[i]()[0])]:
        """Borrow all of segment i with the mutability of the collection."""
        return self._column[i]()[:]

    def visit[*Fs: _SegmentOperation](self, *callbacks: *Fs):
        """Visit in declaration order and discard each callback result."""
        comptime assert Fs.length == Self.Ts.length, "one visitor per segment"
        comptime for i in range(Self.Ts.length):
            comptime assert (
                Fs[i].Element == Self.Ts[i]
            ), "invalid segment visitor"
            ref items = self._column[i]()
            for k in range(len(items)):
                _ = callbacks[i].apply(rebind[Fs[i].Element](items[k]))

    def remove_if[*Fs: _SegmentOperation](mut self, *predicates: *Fs) -> Int:
        """Remove every match stably in linear time. Return the number erased.
        """
        comptime assert Fs.length == Self.Ts.length, "one predicate per segment"
        var removed = 0
        comptime for i in range(Self.Ts.length):
            comptime assert (
                Fs[i].Element == Self.Ts[i] and Fs[i].Result == Bool
            ), "invalid segment predicate"
            ref items = self._column[i]()
            var out_index = 0
            for j in range(len(items)):
                var erase = rebind[Bool](
                    predicates[i].apply(rebind[Fs[i].Element](items[j]))
                )
                comptime if conforms_to(
                    Self.Ts[i], Copyable
                ) and is_trivially_copyable[
                    Self.Ts[i]
                ] and is_trivially_deinitable[
                    Self.Ts[i]
                ]:
                    # Only the prefix up to out_index is committed. A rejected
                    # trivial value can be overwritten by the next survivor.
                    items[out_index] = items[j].copy()
                    out_index += Int(not erase)
                else:
                    if not erase:
                        if j != out_index:
                            items.swap_elements(j, out_index)
                        out_index += 1
            removed += len(items) - out_index
            items.shrink(out_index)
        return removed

    def extract_if[*Fs: _SegmentOperation](mut self, *predicates: *Fs) -> Self:
        """Move matches to a new collection, preserving both subsequences.

        Use linear time and at most one segment of temporary storage
        beyond the two resulting collections. Each value is tested once.
        """
        comptime assert Fs.length == Self.Ts.length, "one predicate per segment"
        var selected = Self()
        comptime for i in range(Self.Ts.length):
            comptime assert (
                Fs[i].Element == Self.Ts[i] and Fs[i].Result == Bool
            ), "invalid segment predicate"
            var original = List[Self.Ts[i]]()
            swap(original, self._column[i]())
            for value in original^:
                if rebind[Bool](
                    predicates[i].apply(rebind[Fs[i].Element](value))
                ):
                    selected.append[i](value^)
                else:
                    self.append[i](value^)
        return selected^
