"""Hash lookup with independent sequence order. See docs/blue1/ordered_index.md."""
from std.memory import ArcPointer
from .stable_vector import StableHandle
from .hash_map import HashMap


@fieldwise_init
struct _Item[K: Copyable & Deinitable, V: Movable & Deinitable](Movable):
    var key: Self.K
    var value: Self.V
    var position: ArcPointer[Int]
    var prev: Int
    var next: Int

    def into_pair(deinit self) -> Tuple[Self.K, Self.V]:
        _ = self.position^
        return self.key^, self.value^


struct OrderedIndex[
    K: Copyable & Deinitable & Hashable & Equatable, V: Movable & Deinitable
](Movable, Sized):
    """Stable tokens name live slots in an explicitly linked order."""

    comptime Item = _Item[Self.K, Self.V]
    var _map: HashMap[Self.K, Int]
    var _slots: List[Optional[Self.Item]]
    var _free: List[Int]
    var _head: Int
    var _tail: Int

    def __init__(out self):
        self._map = HashMap[Self.K, Int]()
        self._slots = List[Optional[Self.Item]]()
        self._free = List[Int]()
        self._head = -1
        self._tail = -1

    def __len__(self) -> Int:
        return len(self._map)

    def get(
        self, key: Self.K
    ) -> Optional[Self.V] where conforms_to(Self.V, Copyable):
        if case .some(i) = self._map.get(key):
            return self._slots[i].value().value.copy()
        return None

    def handle(self, key: Self.K) raises -> StableHandle:
        var i = self._map.borrow_value(key)
        return StableHandle(self._slots[i].value().position)

    def _link(mut self, left: Int, right: Int):
        if left < 0:
            self._head = right
        else:
            self._slots[left].value().next = right
        if right < 0:
            self._tail = left
        else:
            self._slots[right].value().prev = left

    def insert(mut self, var key: Self.K, var value: Self.V) raises -> Bool:
        var i = len(self._slots)
        if len(self._free):
            i = self._free[len(self._free) - 1]
        if not self._map._insert[False](key.copy(), i):
            return False
        var item = Self.Item(key^, value^, ArcPointer(i), -1, -1)
        if len(self._free):
            _ = self._free.pop()
            self._slots[i] = item^
        else:
            self._slots.append(item^)
        var tail = self._tail
        self._link(tail, i)
        self._link(i, -1)
        return True

    def _unlink(mut self, i: Int):
        var prev = self._slots[i].value().prev
        var next = self._slots[i].value().next
        self._link(prev, next)

    def _promote(mut self, i: Int):
        # A live slot moves without moving the key or value.
        if i != self._tail:
            self._unlink(i)
            var last = self._tail
            self._link(last, i)
            self._link(i, -1)

    def _assign_recent(mut self, var key: Self.K, var value: Self.V) raises:
        if case .some(i) = self._map.get(key):
            self._slots[i].value().value = value^
            self._promote(i)
        else:
            _ = self.insert(key^, value^)

    def _take_at(mut self, i: Int) -> Self.Item:
        self._unlink(i)
        var item = self._slots[i].take()
        _ = self._map.remove(item.key)
        self._free.append(i)
        return item^

    def remove(mut self, key: Self.K) -> Bool:
        if case .some(i) = self._map.get(key):
            _ = self._take_at(i)
            return True
        return False

    def _detach(mut self, h: StableHandle) raises -> Int:
        var i = h._index[]
        if 0 <= i and i < len(self._slots) and self._slots[i]:
            if self._slots[i].value().position is h._index:
                self._unlink(i)
                return i
        raise Error("invalid sequence handle")

    def to_front(mut self, h: StableHandle) raises:
        var i = self._detach(h)
        var first = self._head
        self._link(-1, i)
        self._link(i, first)

    def to_back(mut self, h: StableHandle) raises:
        var i = self._detach(h)
        var last = self._tail
        self._link(last, i)
        self._link(i, -1)

    def keys(self) -> List[Self.K]:
        var out_keys = List[Self.K](capacity=len(self))
        var i = self._head
        while i >= 0:
            out_keys.append(self._slots[i].value().key.copy())
            i = self._slots[i].value().next
        return out_keys^
