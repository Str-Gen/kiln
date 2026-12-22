"""A mutable random-access order over unique keys. See docs/blue1/random_access_index.md."""

from .hash_map import HashMap
from .stable_vector import StableHandle, StableVector


@fieldwise_init
struct _Record[K: Copyable & Deinitable, V: Movable & Deinitable](Movable):
    var key: Self.K
    var value: Self.V


struct RandomAccessIndex[
    K: Copyable & Deinitable & Hashable & Equatable, V: Movable & Deinitable
](Movable, Sized):
    """Own stable rows. Positions change while live handles follow their rows.
    """

    comptime Row = _Record[Self.K, Self.V]
    var _rows: StableVector[Self.Row]
    var _by_key: HashMap[Self.K, StableHandle]

    def __init__(out self):
        """Start empty in O(1)."""
        self._rows = StableVector[Self.Row]()
        self._by_key = HashMap[Self.K, StableHandle]()

    def __len__(self) -> Int:
        """Return the number of records in O(1)."""
        return len(self._rows)

    def handle(self, key: Self.K) raises -> StableHandle:
        """Copy the row token in expected O(1). Missing keys raise."""
        return self._by_key.borrow_value(key).copy()

    def index(self, h: StableHandle) raises -> Int:
        """Resolve a live token in O(1). Stale or foreign tokens raise."""
        return self._rows.index(h)

    def __getitem__(self, i: Int) raises -> ref[self._rows[0].value] Self.V:
        """Borrow by position until mutation in O(1). Invalid positions raise.
        """
        return self._rows[i].value

    def key_at(self, i: Int) raises -> ref[self._rows[0].key] Self.K:
        """Borrow the key until mutation in O(1). Invalid positions raise."""
        return self._rows[i].key

    def lookup(self, key: Self.K) raises -> ref[self._rows[0].value] Self.V:
        """Borrow a value until mutation in expected O(1). Missing keys raise.
        """
        return self[self.index(self._by_key.borrow_value(key))]

    def append(mut self, var key: Self.K, var value: Self.V) raises -> Bool:
        """Consume and append unless duplicate. Expected amortized O(1)."""
        if key in self._by_key:
            return False
        var n = len(self)
        # Preflight the only checked growth before installing a record.
        self._by_key.reserve(n + 1)
        var h = self._rows.insert(n, Self.Row(key.copy(), value^))
        _ = self._by_key.insert(key^, h^)
        return True

    def remove(mut self, key: Self.K) raises -> Bool:
        """Erase a row at i in expected O(n-i), returning False on miss."""
        if case .some(h) = self._by_key.get(key):
            var i = self.index(h)
            _ = self._by_key.remove(key)
            self._rows.erase(i)
            return True
        return False

    def _swap(mut self, i: Int, j: Int):
        self._rows._cells.swap_elements(i, j)
        self._rows._cells[i][].position[] = i
        self._rows._cells[j][].position[] = j

    def relocate(mut self, h: StableHandle, target: Int) raises:
        """Move to a final rank in O(1+distance). Reject invalid inputs unchanged.
        """
        var i = self.index(h)
        if target < 0 or target >= len(self):
            raise Error("invalid relocation target")
        var step = 1 if i < target else -1
        while i != target:
            self._swap(i, i + step)
            i += step

    def reorder(mut self, order: List[Int]) raises:
        """Set new[i] to old[order[i]] in O(n+1) time and space.

        Validate the entire permutation before the first exchange.
        """
        var n = len(self)
        if len(order) != n:
            raise Error("wrong permutation length")
        var dest = List[Int](length=n, fill=-1)
        for i in range(n):
            var j = order[i]
            if j < 0 or j >= n or dest[j] >= 0:
                raise Error("invalid permutation")
            dest[j] = i
        for i in range(n):
            while dest[i] != i:
                var j = dest[i]
                self._swap(i, j)
                dest.swap_elements(i, j)
