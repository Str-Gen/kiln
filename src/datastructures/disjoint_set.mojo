"""Union by size with iterative path compression.

External comparison target: Boost disjoint sets.
See docs/references.md for the reference and semantic differences.
"""

from std.sys import size_of


struct DisjointSet(Copyable, Movable, Sized):
    """Partition integer IDs in [0, n) into disjoint components.

    make_set, union and find_set are the CLRS names (4th ed., §19.1);
    union and find_set are the same operations as merge and leader.
    Construction takes O(n) time and space. Union by size bounds tree depth
    by O(log n); path compression gives O(alpha(n)) amortized operations.
    Queries compress paths and therefore require a mutable borrow.
    """

    var _parent_or_size: List[Int]
    var _components: Int

    def __init__(out self, count: Int) raises:
        """Create count singletons. Reject negative or oversized buffers."""
        if count < 0:
            raise Error("count must be nonnegative")
        if count > Int.max // size_of[Int]():
            raise Error("disjoint set storage is too large")
        self._parent_or_size = List[Int](length=count, fill=-1)
        self._components = count

    def __len__(self) -> Int:
        """Return the number of elements in O(1)."""
        return len(self._parent_or_size)

    def component_count(self) -> Int:
        """Return the number of components in O(1)."""
        return self._components

    def make_set(mut self) -> Int:
        """Append a singleton and return its ID, the previous len(self).

        Existing IDs, representatives and sizes are unchanged. Amortized
        O(1), worst O(n) when the buffer grows.
        """
        self._parent_or_size.append(-1)
        self._components += 1
        return len(self) - 1

    def _check_index(self, item: Int) raises:
        if item < 0 or item >= len(self):
            raise Error("element index out of range")

    def _leader(mut self, item: Int) -> Int:
        var root = item
        while self._parent_or_size[root] >= 0:
            root = self._parent_or_size[root]
        var current = item
        while current != root:
            var parent = self._parent_or_size[current]
            self._parent_or_size[current] = root
            current = parent
        return root

    def leader(mut self, item: Int) raises -> Int:
        """Return a representative in O(alpha(n)) amortized time.

        Raises for invalid IDs. Representatives can change after merge.
        """
        self._check_index(item)
        return self._leader(item)

    def find_set(mut self, item: Int) raises -> Int:
        """Return a representative. Textbook name for leader."""
        return self.leader(item)

    def merge(mut self, left: Int, right: Int) raises -> Int:
        """Join components, returning their leader; O(alpha(n)) amortized.

        Validate both IDs before mutating. Repeated merges preserve counts.
        """
        self._check_index(left)
        self._check_index(right)
        var left_root = self._leader(left)
        var right_root = self._leader(right)
        if left_root == right_root:
            return left_root
        if self._parent_or_size[left_root] > self._parent_or_size[right_root]:
            var temporary = left_root
            left_root = right_root
            right_root = temporary
        self._parent_or_size[left_root] += self._parent_or_size[right_root]
        self._parent_or_size[right_root] = left_root
        self._components -= 1
        return left_root

    def union(mut self, left: Int, right: Int) raises -> Int:
        """Join two components, returning their leader. Textbook name for merge.
        """
        return self.merge(left, right)

    def same(mut self, left: Int, right: Int) raises -> Bool:
        """Test connectivity in O(alpha(n)) amortized time."""
        self._check_index(left)
        self._check_index(right)
        var left_root = self._leader(left)
        return left_root == self._leader(right)

    def size(mut self, item: Int) raises -> Int:
        """Return the component size in O(alpha(n)) amortized time."""
        self._check_index(item)
        var root = self._leader(item)
        return -self._parent_or_size[root]
