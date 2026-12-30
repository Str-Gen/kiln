"""Mutable d-ary min-heap. See docs/blue1/handle_heap.md."""
from std.memory import ArcPointer
from .stable_vector import StableHandle


@fieldwise_init
struct _Entry[T: Copyable & Deinitable](Movable):
    var key: Self.T
    var position: ArcPointer[Int]

    def take_key(deinit self) -> Self.T:
        _ = self.position^
        return self.key^


struct HandleHeap[T: Comparable & Copyable & Deinitable, arity: Int = 4](
    Movable, Sized
):
    """Each live token points back to its entry's heap position."""

    var _data: List[_Entry[Self.T]]

    def __init__(out self):
        comptime assert Self.arity >= 2
        self._data = List[_Entry[Self.T]]()

    def __len__(self) -> Int:
        return len(self._data)

    def contains(self, h: StableHandle) -> Bool:
        var i = h._index[]
        return 0 <= i and i < len(self) and self._data[i].position is h._index

    def _swap(mut self, i: Int, j: Int):
        self._data.swap_elements(i, j)
        self._data[i].position[] = i
        self._data[j].position[] = j

    def _repair(mut self, var i: Int):
        # Only one direction can violate the heap order.
        var start = i
        while i:
            var p = (i - 1) // Self.arity
            if not self._data[i].key < self._data[p].key:
                break
            self._swap(i, p)
            i = p
        if start != i:
            return
        while len(self) > 1 and i <= (len(self) - 2) // Self.arity:
            var first = i * Self.arity + 1
            var best = i
            for j in range(first, first + min(Self.arity, len(self) - first)):
                if self._data[j].key < self._data[best].key:
                    best = j
            if i == best:
                break
            self._swap(i, best)
            i = best

    def push(mut self, var key: Self.T) -> StableHandle:
        var token = ArcPointer(len(self))
        self._data.append(_Entry[Self.T](key^, token))
        self._repair(len(self) - 1)
        return StableHandle(token^)

    def insert(mut self, var key: Self.T) -> StableHandle:
        """Add a key and return its handle, as push does. O(log(n+1))."""
        return self.push(key^)

    def minimum(self) raises -> Self.T:
        """Copy the minimum in O(1), as peek does. Empty raises."""
        return self.peek()

    def peek(self) raises -> Self.T:
        if not len(self):
            raise Error("empty heap")
        return self._data[0].key.copy()

    def update(mut self, h: StableHandle, var key: Self.T) raises:
        if not self.contains(h):
            raise Error("invalid heap handle")
        var i = h._index[]
        self._data[i].key = key^
        self._repair(i)

    def decrease_key(mut self, h: StableHandle, var key: Self.T) raises:
        """Replace a key by one no greater. O(log(n+1)).

        Reject an invalid handle or a greater key before mutation.
        """
        if self.contains(h) and self._data[h._index[]].key < key:
            raise Error("decrease_key would increase the key")
        self.update(h, key^)

    def _remove(mut self, i: Int) -> Self.T:
        if i != len(self) - 1:
            self._swap(i, len(self) - 1)
        var removed = self._data.pop()
        removed.position[] = -1
        if i < len(self):
            self._repair(i)
        return removed^.take_key()

    def erase(mut self, h: StableHandle) raises -> Self.T:
        if not self.contains(h):
            raise Error("invalid heap handle")
        return self._remove(h._index[])

    def delete(mut self, h: StableHandle) raises -> Self.T:
        """Transfer the named key, as erase does. O(log(n+1))."""
        return self.erase(h)

    def extract_min(mut self) raises -> Self.T:
        """Transfer the minimum, as pop does. O(log(n+1)). Empty raises."""
        return self.pop()

    def pop(mut self) raises -> Self.T:
        if not len(self):
            raise Error("empty heap")
        return self._remove(0)
