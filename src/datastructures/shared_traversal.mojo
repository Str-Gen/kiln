"""Shared ownership of one private list with independent cursor positions."""

from std.builtin.rebind import downcast
from std.iter import Iterator, Iterable, IterableOwned, StopIteration
from std.memory import ArcPointer

from .strided_view import ViewError


struct SharedTraversal[T: Movable & Deinitable](
    Copyable,
    Iterable where conforms_to(T, Copyable),
    IterableOwned where conforms_to(T, Copyable),
    Iterator where conforms_to(T, Copyable),
    Movable,
    Sized,
):
    """Own a share of a list and a position in its immutable sequence.

    Copies share storage and advance independently. All operations
    take O(1) time and space except final release, which drops the
    n original elements in O(n+1). Finish borrows before moving or
    replacing their cursor. See docs/zip-adapters.md.
    """

    comptime Element = downcast[Self.T, Copyable & Deinitable]
    comptime IteratorType[
        m: Bool, //, o: Origin[mut=m]
    ]: Iterator = SharedTraversal[Self.Element]
    comptime IteratorOwnedType: Iterator = SharedTraversal[Self.Element]

    var _items: ArcPointer[List[Self.T]]
    var _i: Int

    def __init__(out self, var items: List[Self.T]):
        """Take a list, possibly empty. Allocate one shared descriptor."""
        self._items = ArcPointer(items^)
        self._i = 0

    def __len__(self) -> Int:
        """Return the number remaining, zero after exhaustion."""
        return len(self._items.ptr()[]) - self._i

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        """Return exact remaining lower and upper bounds."""
        return len(self), {len(self)}

    def __getitem__(
        self, i: Int
    ) raises ViewError -> ref[self._items.ptr()[][0]] Self.T:
        """Lend a remaining cell immutably. Require 0 <= i < len(self)."""
        if i < 0 or i >= len(self):
            raise ViewError.index_out_of_bounds
        return self._items.ptr()[][self._i + i]

    def __next__(
        mut self,
    ) raises StopIteration -> ref[
        self._items.ptr()[][0]
    ] Self.Element where conforms_to(Self.T, Copyable):
        """Lend a copyable cell and advance. Stay exhausted at the end."""
        return rebind[Self.Element](self._read())

    def __next__(
        mut self,
    ) raises StopIteration -> ref[
        self._items.ptr()[][0]
    ] Self.T where not conforms_to(Self.T, Copyable):
        """Lend a move-only cell and advance. Stay exhausted at the end."""
        return self._read()

    def _read(
        mut self,
    ) raises StopIteration -> ref[self._items.ptr()[][0]] Self.T:
        """Lend the next cell and advance. Stay exhausted at the end."""
        if not len(self):
            raise StopIteration()
        self._i += 1
        return self._items.ptr()[][self._i - 1]

    def __iter__(ref self) -> Self:
        """Fork a cursor at the current position, including the end."""
        return self.copy()

    def __iter__(var self) -> Self:
        """Transfer this share without incrementing its reference count."""
        return self^
