"""Sparse integer set with a logical dense prefix. See docs/blue1/sparse_set.md."""

from std.sys import size_of


struct SparseSet(Copyable, Movable, Sized):
    """Own a subset of [0,u) in O(u+1) storage. Copy independently in O(u+1).

    End all value borrows before mutation, transfer or destruction.
    """

    var _dense: List[Int]
    var _sparse: List[Int]
    var _count: Int

    def __init__(out self, universe: Int) raises:
        """Create an empty set in O(u+1). Reject negative or overflowing sizes.
        """
        if universe < 0 or universe > Int.max // size_of[Int]() // 2:
            raise Error("invalid sparse set universe")
        self._dense = List[Int](length=universe, fill=0)
        self._sparse = List[Int](length=universe, fill=0)
        self._count = 0

    def universe(self) -> Int:
        """Return the exclusive upper bound in O(1)."""
        return len(self._sparse)

    def __len__(self) -> Int:
        """Count live members in O(1)."""
        return self._count

    def values(self) -> type_of(Span(self._dense)):
        """Borrow all live members in unspecified order, possibly empty. O(1).
        """
        return Span(self._dense)[: self._count]

    def contains(self, key: Int) -> Bool:
        """Test membership in O(1). Return False outside the universe."""
        if key < 0 or key >= self.universe():
            return False
        var i = self._sparse[key]
        return i < self._count and self._dense[i] == key

    def add(mut self, key: Int) raises -> Bool:
        """Add a valid key in O(1). False if already present. Raise outside [0,u).
        """
        if key < 0 or key >= self.universe():
            raise Error("invalid sparse set key")
        if self.contains(key):
            return False
        self._dense[self._count] = key
        self._sparse[key] = self._count
        self._count += 1
        return True

    def remove(mut self, key: Int) raises -> Bool:
        """Erase a valid key in O(1). False if absent. Raise outside [0,u)."""
        if key < 0 or key >= self.universe():
            raise Error("invalid sparse set key")
        if not self.contains(key):
            return False
        var i = self._sparse[key]
        self._count -= 1
        if i != self._count:
            var last = self._dense[self._count]
            self._dense[i] = last
            self._sparse[last] = i
        return True

    def clear(mut self):
        """Logically empty the set in O(1). Retain both initialized arrays."""
        self._count = 0
