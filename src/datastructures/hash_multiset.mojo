"""Positive multiplicities over HashMap. See docs/blue1/hash_multiset.md."""
from .hash_map import HashMap, _default_hash


struct HashMultiSet[
    K: Copyable & Deinitable & Equatable & Hashable,
    hash_key: def(K) thin -> UInt64 = _default_hash[K],
](Copyable, Movable, Sized):
    """Own one key per equality class with a checked total size."""

    var _counts: HashMap[Self.K, Int, Self.hash_key]
    var _size: Int

    def __init__(out self):
        self._counts = HashMap[Self.K, Int, Self.hash_key]()
        self._size = 0

    def __len__(self) -> Int:
        return self._size

    def distinct(self) -> Int:
        return len(self._counts)

    def count(self, key: Self.K) -> Int:
        if case .some(n) = self._counts.get(key):
            return n
        return 0

    def insert(mut self, var key: Self.K) raises:
        if self._size == Int.max:
            raise Error("multiset size overflow")
        var n = self.count(key)
        _ = self._counts.insert(key^, n + 1)
        self._size += 1

    def erase_one(mut self, key: Self.K) -> Bool:
        var n = self.count(key)
        if not n:
            return False
        if n == 1:
            _ = self._counts.remove(key)
        else:
            self._counts._update_existing(key, n - 1)
        self._size -= 1
        return True

    def erase_all(mut self, key: Self.K) -> Int:
        var n = self.count(key)
        if n:
            _ = self._counts.remove(key)
            self._size -= n
        return n
