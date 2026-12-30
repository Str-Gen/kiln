"""Union by size with reversible merges and no path compression."""

from std.sys import size_of


@fieldwise_init
struct _Merge(ImplicitlyCopyable, Movable):
    var parent: Int
    var child: Int
    var child_size: Int


def _check_rollback_size(count: Int) raises:
    if count < 0 or count > Int.max // size_of[_Merge]():
        raise Error("invalid rollback disjoint set size")


struct RollbackDisjointSet(Copyable, Movable, Sized):
    """Own a reversible partition of integer IDs in [0, n).

    make_set, union and find_set are the CLRS names (4th ed., §19.1);
    union and find_set are the same operations as merge and leader.
    Construction/copy and storage are O(n+1). Queries and merges are
    O(log(n+1)) worst case; queries never mutate. History has n slots,
    avoiding allocations during merge/rollback, including after copying.
    See docs/rollback-disjoint-set.md for snapshot lifetime rules.
    """

    var _parent_or_size: List[Int]
    var _history: List[_Merge]
    var _depth: Int
    var _components: Int

    def __init__(out self, count: Int) raises:
        """Create singletons in O(count+1). Reject negative or oversized buffers.
        """
        _check_rollback_size(count)
        self._parent_or_size = List[Int]()
        self._history = List[_Merge]()
        self._parent_or_size.reserve(count)
        self._history.reserve(count)
        for _ in range(count):
            self._parent_or_size.append(-1)
            self._history.append(_Merge(0, 0, 0))
        self._depth = 0
        self._components = count

    def __len__(self) -> Int:
        """Return the element count in O(1), including zero."""
        return len(self._parent_or_size)

    def component_count(self) -> Int:
        """Return the current component count in O(1); zero when empty."""
        return self._components

    def make_set(mut self) -> Int:
        """Append a singleton and return its ID, the previous len(self).

        This is not a logged merge: rollback keeps the new element and
        undoes only its merges, and all snapshots stay valid. Amortized
        O(1), worst O(n) when the buffers grow.
        """
        self._parent_or_size.append(-1)
        self._history.append(_Merge(0, 0, 0))
        self._components += 1
        return len(self) - 1

    def _check_index(self, item: Int) raises:
        if item < 0 or item >= len(self):
            raise Error("element index out of range")

    def _leader(self, item: Int) -> Int:
        var root = item
        while self._parent_or_size[root] >= 0:
            root = self._parent_or_size[root]
        return root

    def leader(self, item: Int) raises -> Int:
        """Read a representative in O(log(n+1)); reject invalid IDs.

        Representatives can change after merge or rollback.
        """
        self._check_index(item)
        return self._leader(item)

    def find_set(self, item: Int) raises -> Int:
        """Read a representative. Textbook name for leader."""
        return self.leader(item)

    def same(self, left: Int, right: Int) raises -> Bool:
        """Read connectivity in O(log(n+1)); reject either invalid ID."""
        self._check_index(left)
        self._check_index(right)
        return self._leader(left) == self._leader(right)

    def size(self, item: Int) raises -> Int:
        """Read component size in O(log(n+1)); reject invalid IDs."""
        self._check_index(item)
        return -self._parent_or_size[self._leader(item)]

    def merge(mut self, left: Int, right: Int) raises -> Int:
        """Join components and return their leader in O(log(n+1)).

        Validate both IDs before mutation. Self/redundant merges do not
        log changes. Equal sizes retain the left component's leader.
        """
        self._check_index(left)
        self._check_index(right)
        var parent = self._leader(left)
        var child = self._leader(right)
        if parent == child:
            return parent
        if self._parent_or_size[parent] > self._parent_or_size[child]:
            var temporary = parent
            parent = child
            child = temporary
        self._history[self._depth] = _Merge(
            parent, child, self._parent_or_size[child]
        )
        self._depth += 1
        self._parent_or_size[parent] += self._parent_or_size[child]
        self._parent_or_size[child] = parent
        self._components -= 1
        return parent

    def union(mut self, left: Int, right: Int) raises -> Int:
        """Join two components, returning their leader. Textbook name for merge.
        """
        return self.merge(left, right)

    def snapshot(self) -> Int:
        """Return history depth in O(1), initially zero even when empty.

        Tokens name prefixes of this history, not persistent versions.
        Rolling back below a token invalidates it, even if depth regrows.
        Copies may reuse tokens from their shared prefix. Foreign/stale
        in-range tokens cannot be detected; callers must not pass them.
        """
        return self._depth

    def rollback(mut self, token: Int) raises:
        """Restore a valid snapshot in O(k+1), undoing k logged merges.

        Reject token < 0 or token > snapshot() before mutation. Each undo
        takes O(1); current-depth rollback is a no-op. Discarded future
        tokens are invalidated. rollback(0) restores all singletons.
        """
        if token < 0 or token > self._depth:
            raise Error("snapshot depth out of range")
        while self._depth > token:
            self._depth -= 1
            var change = self._history[self._depth]
            self._parent_or_size[change.parent] -= change.child_size
            self._parent_or_size[change.child] = change.child_size
            self._components += 1
