"""Unique ownership, extraction and transfer of individually allocated objects."""
from std.memory import OwnedPointer, unsafe_uninit_move_n
from std.sys import size_of
from .bounds import _bound_index


enum PointerContainerError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid position or range, excessive length, or a missing key."""

    case invalid_index
    case invalid_range
    case too_large
    case missing_key


def _index(i: Int, length: Int) raises PointerContainerError:
    if i < 0 or i >= length:
        raise PointerContainerError.invalid_index


struct PointerVector[T: Deinitable](Movable, Sized):
    """Move unique allocations in an ordered sequence.

    Structural changes move owners without relocating payloads. End all
    borrows before structural edits. A consuming argument is surrendered
    even on failure. Costs exclude allocation and user destructors.
    """

    var _items: List[OwnedPointer[Self.T]]

    def __init__(out self):
        """Create an empty sequence in constant time."""
        self._items = List[OwnedPointer[Self.T]]()

    def __len__(self) -> Int:
        """Return the number of owners in constant time."""
        return len(self._items)

    def __getitem__(
        ref self, i: Int
    ) raises PointerContainerError -> ref[self._items[0][]] Self.T:
        """Borrow an element by zero-based index in O(1)."""
        _index(i, len(self))
        return self._items[i][]

    def adopt(mut self, var owner: OwnedPointer[Self.T]):
        """Append an existing allocation in amortized O(1) time."""
        self._items.append(owner^)

    def insert(
        mut self, i: Int, var owner: OwnedPointer[Self.T]
    ) raises PointerContainerError:
        """Insert before i, allowing the end. O(n+1) worst-case work."""
        if i < 0 or i > len(self):
            raise PointerContainerError.invalid_index
        self._items.insert(i, owner^)

    def extract(
        mut self, i: Int
    ) raises PointerContainerError -> OwnedPointer[Self.T]:
        """Remove and return the owner at i. O(n-i) work."""
        _index(i, len(self))
        return self._items.pop(i)

    def replace(
        mut self, i: Int, var owner: OwnedPointer[Self.T]
    ) raises PointerContainerError -> OwnedPointer[Self.T]:
        """Exchange owners in constant time, returning the displaced one."""
        _index(i, len(self))
        swap(self._items[i], owner)
        return owner^

    def _reverse(mut self, start: Int, stop: Int):
        for i in range((stop - start) // 2):
            self._items.swap_elements(start + i, stop - 1 - i)

    def transfer(
        mut self, at: Int, mut source: Self, start: Int, stop: Int
    ) raises PointerContainerError:
        """Transfer source[start:stop] in order before at, including the end.

        Require distinct sequences. Check both ranges before changing
        either sequence. O(len(self)+len(source)+1) worst-case time with
        constant scratch beyond destination growth. A transfer of the
        whole source to an empty destination takes constant time.
        """
        if at < 0 or at > len(self):
            raise PointerContainerError.invalid_index
        if start < 0 or stop < start or stop > len(source):
            raise PointerContainerError.invalid_range
        var n = stop - start
        if not n:
            return
        if n > Int.max // size_of[OwnedPointer[Self.T]]() - len(self):
            raise PointerContainerError.too_large
        if n == len(source) and not len(self):
            swap(self._items, source._items)
            return
        var old = len(self)
        # SAFETY: n is positive and the final allocation size was checked.
        # Move the destination suffix into its final position, leaving
        # exactly n uninitialized elements at the insertion point. Nothing can raise until
        # the gap is filled and both sequences own only live entries.
        self._items.resize(unsafe_uninit_length=old + n)
        var dst = self._items.unsafe_ptr().unsafe_offset(at)
        if at < old:
            # Only this overlap-aware call can alias the two ranges.
            # Its untracked destination never escapes.
            unsafe_uninit_move_n[overlapping=True](
                dest=dst.unsafe_offset(n).unsafe_origin_cast[
                    MutUntrackedOrigin
                ](),
                src=dst,
                count=old - at,
            )
        if stop == len(source):
            for i in range(n - 1, -1, -1):
                dst.unsafe_offset(i).unsafe_write(source._items.pop())
            return
        # Rotate the run behind the surviving suffix in reverse order.
        # Popping that suffix of n owners now yields the original run.
        source._reverse(stop, len(source))
        source._reverse(start, len(source))
        for i in range(n):
            dst.unsafe_offset(i).unsafe_write(source._items.pop())

    def clone_with(
        self, clone: Some[def(Self.T) raises -> OwnedPointer[Self.T]]
    ) raises -> Self:
        """Build independent owners in index order using the supplied policy.

        O(n+1) work and output slots plus callback costs. On failure,
        discard all completed clones and propagate the callback error.
        External callback effects remain observable.
        """
        var result = Self()
        result._items.reserve(len(self))
        for i in range(len(self)):
            result.adopt(clone(self._items[i][]))
        return result^


@fieldwise_init
struct _Entry[K: Comparable & Movable & Deinitable, T: Deinitable](Movable):
    var key: Self.K
    var value: OwnedPointer[Self.T]

    def take(deinit self) -> OwnedPointer[Self.T]:
        return self.value^


def _less[
    K: Comparable & Movable & Deinitable, T: Deinitable
](entry: _Entry[K, T], key: K) -> Bool:
    return entry.key < key


struct PointerMap[K: Comparable & Movable & Deinitable, T: Deinitable](
    Movable, Sized
):
    """Sorted keys with stable, individually owned values.

    Use a pure strict weak ordering for keys. Equivalence means neither
    key is less. End borrows before editing or moving the map. Key
    movement preserves payload addresses. Costs exclude user operations.
    """

    var _entries: List[_Entry[Self.K, Self.T]]

    def __init__(out self):
        """Create an empty map in O(1)."""
        self._entries = List[_Entry[Self.K, Self.T]]()

    def __len__(self) -> Int:
        """Return the number of stored keys in O(1)."""
        return len(self._entries)

    def _bound(self, key: Self.K) -> Int:
        return _bound_index(self._entries, key, _less[Self.K, Self.T])

    def _find(self, key: Self.K) -> Int:
        var i = self._bound(key)
        if i < len(self) and not (key < self._entries[i].key):
            return i
        return len(self)

    def __contains__(self, key: Self.K) -> Bool:
        """Test key membership in O(log(n+1)) comparisons."""
        return self._find(key) != len(self)

    def key_at(
        self, i: Int
    ) raises PointerContainerError -> ref[self._entries[0].key] Self.K:
        """Borrow the key at sorted position i in O(1)."""
        _index(i, len(self))
        return self._entries[i].key

    def __getitem__(
        ref self, key: Self.K
    ) raises PointerContainerError -> ref[self._entries[0].value[]] Self.T:
        """Borrow the value for a present key in O(log(n+1)) comparisons."""
        var i = self._find(key)
        if i == len(self):
            raise PointerContainerError.missing_key
        return self._entries[i].value[]

    def insert(
        mut self, var key: Self.K, var owner: OwnedPointer[Self.T]
    ) -> Optional[OwnedPointer[Self.T]]:
        """Insert and return None, or return the incoming owner on a duplicate.

        Consume the key in either case. O(log(n+1)) comparisons with
        up to O(n+1) moves of entries on insertion.
        """
        var i = self._bound(key)
        if i < len(self) and not (key < self._entries[i].key):
            return owner^
        self._entries.insert(i, _Entry[Self.K, Self.T](key^, owner^))
        return None

    def replace(
        mut self, key: Self.K, var owner: OwnedPointer[Self.T]
    ) raises PointerContainerError -> OwnedPointer[Self.T]:
        """Exchange a present value in O(log(n+1)) comparisons.

        Consume the new owner even on a missing key. Keep the original key.
        """
        var i = self._find(key)
        if i == len(self):
            raise PointerContainerError.missing_key
        swap(self._entries[i].value, owner)
        return owner^

    def extract(mut self, key: Self.K) -> Optional[OwnedPointer[Self.T]]:
        """Remove a value and return its owner, or None for a missing key.

        O(log(n+1)) comparisons plus O(n) worst-case entry moves on a hit.
        """
        var i = self._find(key)
        if i == len(self):
            return None
        return self._entries.pop(i).take()
