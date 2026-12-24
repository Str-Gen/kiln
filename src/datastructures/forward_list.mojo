"""Owned singly linked records with checked predecessor cursors."""
from std.sys import size_of
from std.builtin.rebind import downcast
from std.iter import Iterator, Iterable, IterableOwned, StopIteration
from .slot_arena import SlotArena, SlotKey, _Slot


enum ForwardListError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid position, missing item to edit or invalid storage request."""

    case invalid_cursor
    case no_successor
    case invalid_capacity


@fieldwise_init
struct ForwardCursor(Copyable, Equatable, Movable):
    """An opaque position from one ForwardList. Copy or compare in O(1).

    A cursor retains just an identity token, index and generation. Use
    unmodified cursors supplied by the list. Cursors survive owner moves,
    storage growth, reversal and splicing. Erasure invalidates the cursor
    of the erased node. No cursor keeps an element alive.
    """

    var _key: SlotKey

    def __eq__(self, other: Self) -> Bool:
        """Compare identities in O(1), including after erasure."""
        return self._key == other._key


@fieldwise_init
struct _Node[T: Movable & Deinitable](Movable):
    var next: Int
    var value: Self.T

    def take(deinit self) -> Self.T:
        return self.value^


@fieldwise_init
struct _Items[mut: Bool, //, T: Movable & Deinitable, origin: Origin[mut=mut]](
    Movable
):
    var slots: Span[_Slot[_Node[Self.T]], Self.origin]
    var current: Int
    var remaining: Int

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        return (self.remaining, {self.remaining})

    def __next__(
        mut self,
    ) raises StopIteration -> ref[
        origin_of(self.slots[0].value.value().value)
    ] Self.T:
        if self.current == -1:
            raise StopIteration()
        var i = self.current
        self.current = self.slots[i].value.value().next
        self.remaining -= 1
        return self.slots[i].value.value().value


@fieldwise_init
struct _View[mut: Bool, //, T: Copyable & Deinitable, origin: Origin[mut=mut]](
    Iterator, Movable
):
    # The pinned Iterator trait materializes an owned Element when
    # called through the trait, so only copyable elements qualify.
    comptime Element = Self.T
    var items: _Items[Self.T, Self.origin]

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        return self.items.bounds()

    def __next__(
        mut self,
    ) raises StopIteration -> ref[
        origin_of(self.items.slots[0].value.value().value)
    ] Self.T:
        return self.items.__next__()


struct ForwardList[T: Movable & Deinitable](
    Iterable where conforms_to(T, Copyable), IterableOwned, Movable, Sized
):
    """Singly linked sequence with stable predecessor cursors.

    One next index per node. Slots are reused with generation checks.
    O(1+s) storage and destruction at high-water slot capacity s.
    End value borrows before structural changes, moves or destruction.
    Insertion moves its argument, even on a validation error. Other
    failures also leave the list unchanged. Costs exclude element work.
    """

    comptime Node = _Node[Self.T]
    comptime IteratorOwnedType: Iterator = _Drain[Self.T]
    comptime _Elements[owner: Origin] = owner._get_owned_interior["node"]
    comptime IteratorType[
        iterable_mut: Bool, //, iterable_origin: Origin[mut=iterable_mut]
    ]: Iterator = _View[
        downcast[Self.T, Copyable & Deinitable], Self._Elements[iterable_origin]
    ]
    var _arena: SlotArena[Self.Node]
    var _head: Int

    def __init__(out self):
        """Own an empty sequence with a new identity in O(1)."""
        self._arena = SlotArena[Self.Node]()
        self._head = -1

    def __len__(self) -> Int:
        """Return the number of live elements in O(1)."""
        return len(self._arena)

    def _slots(
        ref self,
    ) -> Span[_Slot[Self.Node], Self._Elements[origin_of(self)]]:
        # SAFETY: The arena owns this contiguous prefix for exactly the
        # lifetime of the list interior. Any structural edit through the
        # list invalidates that origin, including edits that keep capacity.
        var data = self._arena._slots.unsafe_ptr().unsafe_origin_cast[
            Self._Elements[origin_of(self)]
        ]()
        return Span(unsafe_ptr=data, length=len(self._arena._slots))

    def __iter__(
        ref self,
    ) -> Self.IteratorType[origin_of(self)] where conforms_to(Self.T, Copyable):
        """Borrow live elements in link order with no cursor allocations.

        O(1) setup and work per step. Empty lists stop immediately.
        End the iterator and all borrows before structural edits or moves.
        """
        return {{self._slots(), self._head, len(self)}}

    def __iter__(
        ref self,
    ) -> _Items[Self.T, Self._Elements[origin_of(self)]] where not conforms_to(
        Self.T, Copyable
    ):
        """As borrowed iteration, also supporting move-only records in for loops.
        """
        return {self._slots(), self._head, len(self)}

    def __iter__(var self) -> Self.IteratorOwnedType:
        """Consume the list and move out its elements from head to tail.

        O(1) setup and work per step. Invalidate all cursors for use
        by the caller. Dropping early destroys all remaining values.
        """
        return {self^}

    def reserve_slots(mut self, count: Int) raises ForwardListError:
        """Ensure capacity for count slots, including any retired slots.

        Empty capacity and smaller requests are no-ops. Reject negative
        or overflowing byte sizes. O(1) if sufficient, O(s) on growth.
        Cursors stay valid. Insertions within capacity cost O(1) each.
        """
        if count < 0 or count > Int.max // size_of[_Slot[Self.Node]]():
            raise ForwardListError.invalid_capacity
        self._arena._slots.reserve(count)

    def before_begin(self) -> ForwardCursor:
        """Own a predecessor of the head, also valid when empty. O(1)."""
        return ForwardCursor(SlotKey(self._arena._owner, -1, 0))

    def contains(self, position: ForwardCursor) -> Bool:
        """Recognize a live cursor or this list's before_begin in O(1)."""
        if position._key._slot == -1:
            return position._key._owner is self._arena._owner
        return self._arena.contains(position._key)

    def _slot(self, position: ForwardCursor) raises ForwardListError -> Int:
        if not self.contains(position):
            raise ForwardListError.invalid_cursor
        return position._key._slot

    def _node(
        ref self, i: Int
    ) -> ref[self._arena._slots[0].value.value()] Self.Node:
        return self._arena._slots[i].value.value()

    def _after(self, p: Int) -> Int:
        return self._head if p == -1 else self._node(p).next

    def _successor(self, p: Int) raises ForwardListError -> Int:
        var i = self._after(p)
        if i == -1:
            raise ForwardListError.no_successor
        return i

    def _connect(mut self, p: Int, i: Int):
        if p == -1:
            self._head = i
        else:
            self._node(p).next = i

    def next(
        self, position: ForwardCursor
    ) raises ForwardListError -> Optional[ForwardCursor]:
        """Own the successor or None if absent. Reject stale or foreign cursors.

        O(1). Pass before_begin to access the first cursor.
        """
        var i = self._after(self._slot(position))
        if i == -1:
            return None
        return ForwardCursor(self._arena._key(i))

    def value_after(
        ref self, position: ForwardCursor
    ) raises ForwardListError -> ref[
        self._arena._slots[0].value.value().value
    ] Self.T:
        """Borrow the next value in O(1), including after before_begin.

        Reject stale or foreign positions and missing successors.
        The borrow prevents structural edits while in use.
        """
        var i = self._successor(self._slot(position))
        return self._node(i).value

    def __getitem__(
        ref self, position: ForwardCursor
    ) raises ForwardListError -> ref[
        self._arena._slots[0].value.value().value
    ] Self.T:
        """Borrow one live value in O(1). Reject before_begin and invalid cursors.
        """
        var i = self._slot(position)
        if i == -1:
            raise ForwardListError.invalid_cursor
        return self._node(i).value

    def _insert(mut self, p: Int, var value: Self.T) -> ForwardCursor:
        var after = self._after(p)
        var key = self._arena.insert(Self.Node(after, value^))
        self._connect(p, key._slot)
        return ForwardCursor(key^)

    def push_front(mut self, var value: Self.T) -> ForwardCursor:
        """Move in a new first element and own its cursor.

        Works on empty lists. O(1) amortized, O(s) on storage growth.
        """
        return self._insert(-1, value^)

    def insert_after(
        mut self, position: ForwardCursor, var value: Self.T
    ) raises ForwardListError -> ForwardCursor:
        """Move in a successor and own its cursor. Accept before_begin.

        Reject stale and foreign cursors before modifying the list.
        O(1) amortized, O(s) on storage growth.
        """
        var p = self._slot(position)
        return self._insert(p, value^)

    def _remove(mut self, p: Int, i: Int) -> Self.T:
        var node = self._arena._remove_at(i)
        self._connect(p, node.next)
        return node^.take()

    def pop_front(mut self) raises ForwardListError -> Self.T:
        """Move out the head and invalidate its cursor in O(1). Reject empty."""
        var i = self._successor(-1)
        return self._remove(-1, i)

    def erase_after(
        mut self, position: ForwardCursor
    ) raises ForwardListError -> Self.T:
        """Move out the successor, invalidating only its cursor in O(1).

        Accept before_begin. Reject stale or foreign predecessors,
        then reject a missing successor.
        """
        var p = self._slot(position)
        var i = self._successor(p)
        return self._remove(p, i)

    def splice_after(
        mut self, destination: ForwardCursor, source: ForwardCursor
    ) raises ForwardListError:
        """Relink the successor of source after destination here in O(1).

        Validate both predecessors, allowing before_begin, then require
        a successor. No change for equal positions or a destination at
        the moved node. No payload moves or cursor invalidation.
        """
        var dest = self._slot(destination)
        var p = self._slot(source)
        var i = self._successor(p)
        if p == dest or i == dest:
            return
        self._connect(p, self._node(i).next)
        self._node(i).next = self._after(dest)
        self._connect(dest, i)

    def reverse(mut self):
        """Reverse links in O(n+1) time with constant scratch. Empty is unchanged.

        Preserve every cursor without moving elements.
        """
        var prev = -1
        var i = self._head
        while i != -1:
            var following = self._node(i).next
            self._node(i).next = prev
            prev = i
            i = following
        self._head = prev

    def clear(mut self):
        """Drop all elements in O(n+1). Keep storage and the head predecessor.

        Invalidate all other live cursors. Empty is a no-op.
        """
        while self._head != -1:
            _ = self._remove(-1, self._head)


@fieldwise_init
struct _Drain[T: Movable & Deinitable](IterableOwned, Iterator, Movable):
    comptime Element = Self.T
    comptime IteratorOwnedType = Self
    var data: ForwardList[Self.T]

    def __iter__(var self) -> Self:
        return self^

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        var n = len(self.data)
        return (n, {n})

    def __next__(mut self) raises StopIteration -> Self.T:
        var i = self.data._head
        if i == -1:
            raise StopIteration()
        return self.data._remove(-1, i)
