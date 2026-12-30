"""A Fibonacci forest with stable keys and iterative cascading cuts."""

from std.sys import size_of
from .slot_arena import SlotArena, SlotKey


@fieldwise_init
struct _FibNode[T: Movable & Deinitable](Movable):
    var parent: Int
    var child: Int
    var prev: Int
    var next: Int
    var degree: Int
    var marked: Bool
    var value: Self.T

    def take(deinit self) -> Self.T:
        return self.value^


struct AddressableFibonacciHeap[
    T: Movable & Deinitable, before: def(T, T) thin -> Bool
](Movable, Sized):
    """Own values with a stable strict weak order. The first value wins.

    before(a,b) means a has higher priority than b. Ties are unstable.
    Keys survive moves. End borrows before mutation, moves or destruction.
    Storage is O(s+1) for s allocated slots. Comparator and payload work
    count as constant. See docs/addressable-storage.md.
    """

    # A rank d needs at least F(d+2) nodes, hence at least 2^(d/2).
    # Twice the bit width covers all degrees of an Int-indexed arena.
    comptime _RANKS = 16 * size_of[Int]()
    var _arena: SlotArena[_FibNode[Self.T]]
    var _roots: Int
    var _top: Int

    def __init__(out self):
        """Create an empty forest in O(1)."""
        self._arena = SlotArena[_FibNode[Self.T]]()
        self._roots = -1
        self._top = -1

    def __len__(self) -> Int:
        """Return the number of live keys in O(1)."""
        return len(self._arena)

    def contains(self, key: SlotKey) -> Bool:
        """Check owner and liveness in O(1)."""
        return self._arena.contains(key)

    def _node(
        ref self, i: Int
    ) -> ref[self._arena._slots[0].value.value()] _FibNode[Self.T]:
        return self._arena._slots[i].value.value()

    def __getitem__(
        self, key: SlotKey
    ) raises -> ref[self._arena._slots[0].value.value().value] Self.T:
        """Borrow a live value read-only in O(1). Reject stale or foreign keys.
        """
        return self._arena[key].value

    def peek(
        self,
    ) raises -> ref[self._arena._slots[0].value.value().value] Self.T:
        """Borrow the best value read-only in O(1). Raise if empty."""
        if self._top == -1:
            raise Error("empty Fibonacci heap")
        return self._node(self._top).value

    def _before(self, i: Int, j: Int) -> Bool:
        return Self.before(self._node(i).value, self._node(j).value)

    def _prepend(mut self, i: Int, head: Int, parent: Int):
        self._node(i).parent = parent
        self._node(i).prev = -1
        self._node(i).next = head
        self._node(i).marked = False
        if head != -1:
            self._node(head).prev = i

    def _root(mut self, i: Int):
        self._prepend(i, self._roots, -1)
        self._roots = i
        if self._top == -1 or self._before(i, self._top):
            self._top = i

    def push(mut self, var value: Self.T) -> SlotKey:
        """Add a singleton and return its key. Amortized O(1), O(s) on growth.
        """
        var key = self._arena.insert(
            _FibNode[Self.T](-1, -1, -1, -1, 0, False, value^)
        )
        self._root(key._slot)
        return key^

    def insert(mut self, var value: Self.T) -> SlotKey:
        """Add a value and return its key, as push does. Amortized O(1)."""
        return self.push(value^)

    def minimum(
        self,
    ) raises -> ref[self._arena._slots[0].value.value().value] Self.T:
        """Borrow the value ordered first in O(1), as peek does."""
        return self.peek()

    def _unlink(mut self, i: Int):
        var p = self._node(i).parent
        var left = self._node(i).prev
        var right = self._node(i).next
        if left != -1:
            self._node(left).next = right
        elif p != -1:
            self._node(p).child = right
        else:
            self._roots = right
        if right != -1:
            self._node(right).prev = left
        if p != -1:
            self._node(p).degree -= 1

    def _cut(mut self, var i: Int):
        # The first loss marks a non-root. A second loss moves it to
        # the root list and charges a loss to its own parent.
        while True:
            var p = self._node(i).parent
            self._unlink(i)
            self._root(i)
            if self._node(p).parent == -1:
                return
            if not self._node(p).marked:
                self._node(p).marked = True
                return
            i = p

    def increase(mut self, key: SlotKey, var value: Self.T) raises:
        """Replace a value with one of equal or higher priority.

        Reject a bad key or worse priority before changing the heap.
        Consume the argument even on failure. O(1) amortized, O(n) worst.
        """
        var i = self._arena._index(key)
        if Self.before(self._node(i).value, value):
            raise Error("Fibonacci priority would worsen")
        self._improve(i, value^)

    def decrease_key(mut self, key: SlotKey, var value: Self.T) raises:
        """Move a value toward the minimum, as increase does. O(1) amortized."""
        self.increase(key, value^)

    def _improve(mut self, i: Int, var value: Self.T):
        # The caller has verified the slot and direction of the update.
        self._node(i).value = value^
        var p = self._node(i).parent
        if p != -1:
            if self._before(i, p):
                self._cut(i)
        elif self._before(i, self._top):
            self._top = i

    def _consolidate(mut self):
        if self._roots == -1:
            self._top = -1
            return
        if self._node(self._roots).next == -1:
            self._prepend(self._roots, -1, -1)
            self._top = self._roots
            return
        var degrees = Array[Int, Self._RANKS](fill=-1)
        var high = -1
        var i = self._roots
        self._roots = -1
        self._top = -1
        while i != -1:
            # Save the next root before linking either equal-degree tree.
            var next = self._node(i).next
            var d = self._node(i).degree
            while degrees[d] != -1:
                var other = degrees[d]
                degrees[d] = -1
                if self._before(other, i):
                    i, other = other, i
                self._prepend(other, self._node(i).child, i)
                self._node(i).child = other
                d += 1
                self._node(i).degree = d
            degrees[d] = i
            high = max(high, d)
            i = next
        for j in range(high + 1):
            if degrees[j] != -1:
                self._root(degrees[j])

    def _remove(mut self, i: Int) -> Self.T:
        if self._node(i).parent != -1:
            self._cut(i)
        self._unlink(i)
        # Promote each child. Rebuild every root link and the best root
        # in consolidation, even when removing an arbitrary key.
        var child = self._node(i).child
        while child != -1:
            var next = self._node(child).next
            self._node(child).next = self._roots
            self._roots = child
            child = next
        var node = self._arena._remove_at(i)
        self._consolidate()
        return node^.take()

    def pop(mut self) raises -> Self.T:
        """Remove the best value. Empty raises. O(log(n+1)) amortized, O(n) worst.
        """
        if self._top == -1:
            raise Error("empty Fibonacci heap")
        return self._remove(self._top)

    def erase(mut self, key: SlotKey) raises -> Self.T:
        """Remove a live value. Bad keys raise. O(log(n+1)) amortized, O(n) worst.
        """
        return self._remove(self._arena._index(key))

    def extract_min(mut self) raises -> Self.T:
        """Remove the value ordered first, as pop does. O(log(n+1)) amortized.
        """
        return self.pop()

    def delete(mut self, key: SlotKey) raises -> Self.T:
        """Remove a live value, as erase does. O(log(n+1)) amortized."""
        return self.erase(key)

    def _check(self, i: Int) raises:
        if (
            i < 0
            or i >= self._arena.slot_count()
            or not self._arena._slots[i].value
        ):
            raise Error("invalid Fibonacci link")

    def validate(self) raises:
        """Check links, ranks, root order and slot coverage in O(s+1) time and space.
        """
        if len(self) == 0:
            if self._roots != -1 or self._top != -1:
                raise Error("invalid empty Fibonacci heap")
        else:
            self._check(self._top)
            if self._node(self._top).parent != -1:
                raise Error("Fibonacci top is not a root")
        var seen = List[Bool](length=self._arena.slot_count(), fill=False)
        var parents = List[Int]()
        parents.append(-1)
        var live = 0
        while parents:
            var p = parents.pop()
            var i = self._roots if p == -1 else self._node(p).child
            var prev = -1
            var count = 0
            while i != -1:
                self._check(i)
                ref node = self._node(i)
                if seen[i] or node.parent != p or node.prev != prev:
                    raise Error("invalid Fibonacci siblings")
                if node.degree < 0 or node.degree >= Self._RANKS:
                    raise Error("invalid Fibonacci degree")
                if p == -1:
                    if node.marked or self._before(i, self._top):
                        raise Error("invalid Fibonacci root")
                else:
                    # Older siblings still present are a lower bound on
                    # the degree at linking. At most one child was lost.
                    var older = self._node(p).degree - count - 1
                    if node.degree < older - 1 or self._before(i, p):
                        raise Error("invalid Fibonacci child")
                seen[i] = True
                live += 1
                count += 1
                parents.append(i)
                prev = i
                i = node.next
            if p != -1 and self._node(p).degree != count:
                raise Error("Fibonacci child count mismatch")
        if live != len(self):
            raise Error("Fibonacci size mismatch")
        var free = self._arena._free
        while free != -1:
            if (
                free < 0
                or free >= len(seen)
                or seen[free]
                or self._arena._slots[free].value
            ):
                raise Error("invalid Fibonacci free list")
            seen[free] = True
            free = self._arena._slots[free].next
        var retired = 0
        for i in range(len(seen)):
            if not seen[i]:
                if (
                    self._arena._slots[i].value
                    or self._arena._slots[i].generation != Int.max
                ):
                    raise Error("unreachable Fibonacci slot")
                retired += 1
        if retired != self._arena.retired_count():
            raise Error("invalid retired count")
