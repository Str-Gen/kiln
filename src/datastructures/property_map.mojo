"""Property access independent of graph ownership and physical layout."""

from std.hash import HasherBuilder
from std.sys import size_of


trait ReadablePropertyMap:
    """Borrow a key and return an owned optional. Reads preserve absence."""

    comptime Key: Deinitable
    comptime Value: Copyable & Deinitable

    def get(self, key: Self.Key) raises -> Optional[Self.Value]:
        """Read a possibly absent value. Invalid keys can raise."""
        ...


trait WritablePropertyMap(ReadablePropertyMap):
    """A property map supporting assignment."""

    def put(mut self, key: Self.Key, var value: Self.Value) raises:
        """Consume and assign a value. Invalid keys can raise."""
        ...


struct EdgePropertyMap[T: Copyable & Deinitable](
    Copyable, Movable, Sized, WritablePropertyMap
):
    """Properties stored under a permutation of the original edge IDs.

    Own the values and the inverse permutation. Copy both in O(E+1)
    time and space. End borrows before moving or replacing the owner.
    """

    comptime Key = Int
    comptime Value = Self.T
    var _slots: List[Int]
    var _values: List[Self.T]

    def __init__(out self, ids: List[Int], var values: List[Self.T]) raises:
        """Take values and borrow IDs in storage order, including empty.

        Require equal lengths and each ID in [0,E) once. O(E+1) time
        and space. Reject unrepresentable or invalid layouts.
        """
        var n = len(ids)
        if n != len(values) or n > Int.max // size_of[Int]():
            raise Error("invalid edge property lengths")
        var slots = List[Int](length=n, fill=-1)
        for i in range(n):
            var edge = ids[i]
            if edge < 0 or edge >= n or slots[edge] >= 0:
                raise Error("expected a permutation of edge IDs")
            slots[edge] = i
        self._slots = slots^
        self._values = values^

    def __len__(self) -> Int:
        """Return the domain size in O(1)."""
        return len(self._slots)

    def slot(self, key: Int) raises -> Int:
        """Look up one storage position in O(1). Reject invalid edge IDs."""
        if key < 0 or key >= len(self):
            raise Error("edge outside the property map")
        return self._slots[key]

    def get(self, key: Int) raises -> Optional[Self.T]:
        """Return a copy for any valid ID in O(1) plus copy cost. Else raise."""
        return Optional[Self.T](self._values[self.slot(key)].copy())

    def put(mut self, key: Int, var value: Self.T) raises:
        """Consume a value. Replace one entry in O(1) or raise for bad ID."""
        self._values[self.slot(key)] = value^

    def at(ref self, key: Int) raises -> ref[self._values[0]] Self.T:
        """Lend a valid entry with owner mutability in O(1). Bad IDs raise."""
        return self._values[self.slot(key)]

    def values(ref self) -> type_of(Span(self._values)):
        """Lend storage in physical order with owner mutability in O(1)."""
        return Span(self._values)


comptime _PropertyKey = Copyable & Deinitable & Hashable & Equatable


@fieldwise_init
struct _KeyedMap[
    mut: Bool,
    //,
    K: _PropertyKey,
    V: Copyable & Deinitable,
    S: HasherBuilder,
    o: Origin[mut=mut],
](Copyable, Movable, ReadablePropertyMap, Sized, WritablePropertyMap where mut):
    """Borrow a dictionary. Copies point to the same owner."""

    comptime Key = Self.K
    comptime Value = Self.V
    var _owner: Pointer[Dict[Self.K, Self.V, Self.S], Self.o]

    def __len__(self) -> Int:
        """Return the number of present keys in O(1)."""
        return len(self._owner[])

    def get(self, key: Self.K) raises -> Optional[Self.V]:
        """Copy an assignment or return None. Same costs as Dict.find."""
        return self._owner[].find(key)

    def put(mut self, key: Self.K, var value: Self.V) raises where Self.mut:
        """Copy a key, consume a value and assign. Dict insertion costs."""
        # SAFETY: Self.mut requires exactly the mutable origin. The
        # generic pointer type needs its mutability restated for assignment.
        ref table = self._owner.unsafe_mut_cast[True]()[]
        table[key.copy()] = value^


def keyed_properties[
    K: _PropertyKey, V: Copyable & Deinitable, S: HasherBuilder
](ref table: Dict[K, V, S]) -> _KeyedMap[K, V, S, origin_of(table)]:
    """Lend a dictionary, including empty, as a property map in O(1).

    A mutable dictionary allows assignment. Finish using the view
    before moving or dropping the dictionary. Lookups return copies.
    """
    return _KeyedMap[K, V, S, origin_of(table)](Pointer(to=table))
