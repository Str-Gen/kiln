"""Stable binomial meld by relative tie positions. See docs/blue1/stable_meld_heap.md."""

from std.memory import OwnedPointer


@fieldwise_init
struct MeldEntry[T: Movable & Deinitable](Movable):
    """Own an integer priority and payload. O(1) space plus payload."""

    var priority: Int
    var value: Self.T


@fieldwise_init
struct _Tree[T: Movable & Deinitable](Movable):
    var entry: MeldEntry[Self.T]
    var offset: Int
    var child: Optional[OwnedPointer[Self]]
    var sibling: Optional[OwnedPointer[Self]]

    def take_entry(deinit self) -> MeldEntry[Self.T]:
        _ = self.child^
        _ = self.sibling^
        return self.entry^

    def before(self, other: Self) -> Bool:
        if self.entry.priority != other.entry.priority:
            return self.entry.priority < other.entry.priority
        return self.offset < other.offset


struct StableMeldHeap[T: Movable & Deinitable](Movable, Sized):
    """Own a stable minimum queue of integer priorities. Ties are FIFO.

    Meld places the receiver's ties first. Finish borrows before mutation,
    moves or destruction. O(n+1) nodes plus retained root table capacity.
    """

    comptime Tree = _Tree[Self.T]
    comptime Link = OwnedPointer[Self.Tree]

    var _roots: List[Optional[Self.Link]]
    var _size: Int
    var _next: Int
    # Rank of the earliest minimum, or -1 when empty.
    var _top: Int

    def __init__(out self):
        """Create an empty queue in O(1)."""
        self._roots = List[Optional[Self.Link]]()
        self._size = 0
        self._next = 0
        self._top = -1

    def __len__(self) -> Int:
        """Count live entries in O(1)."""
        return self._size

    def _carry(mut self, var rank: Int, var tree: Self.Link) -> Int:
        while rank < len(self._roots) and self._roots[rank]:
            var other = self._roots[rank].take()
            if other[].before(tree[]):
                swap(other, tree)
            # Convert the losing root from absolute to parent-relative time.
            other[].offset -= tree[].offset
            swap(other[].sibling, tree[].child)
            tree[].child = other^
            rank += 1
        while rank >= len(self._roots):
            self._roots.append(None)
        self._roots[rank] = tree^
        return rank

    def push(mut self, priority: Int, var value: Self.T) raises:
        """Consume a value. O(log(n+2)). Reject exhausted serials before mutation.
        """
        if self._next == Int.max:
            raise Error("stable heap serial exhausted")
        var entry = MeldEntry[Self.T](priority, value^)
        var rank = self._carry(
            0, OwnedPointer(Self.Tree(entry^, self._next, None, None))
        )
        # A carry through the old minimum leaves its slot empty and
        # includes it in the new tree. Otherwise compare the two roots.
        if (
            self._top < 0
            or not self._roots[self._top]
            or self._roots[rank]
            .value()[]
            .before(self._roots[self._top].value()[])
        ):
            self._top = rank
        self._size += 1
        self._next += 1

    def insert(mut self, priority: Int, var value: Self.T) raises:
        """Consume a value, as push does. O(log(n+2))."""
        self.push(priority, value^)

    def meld(mut self, mut donor: Self) raises:
        """Transfer all entries from a distinct donor and leave it empty.

        O(1+log(n+m+1)) for n and m live entries. Preserve both orders,
        shifting donor serials after the receiver. Reject serial overflow
        before changing either queue. Empty donor is a no-op.
        """
        if not len(donor):
            return
        if donor._next > Int.max - self._next:
            raise Error("stable heap meld serial overflow")
        for r in range(len(donor._roots)):
            if donor._roots[r]:
                var root = donor._roots[r].take()
                root[].offset += self._next
                _ = self._carry(r, root^)
        self._size += donor._size
        self._next += donor._next
        donor._roots.clear()
        donor._size = 0
        donor._next = 0
        donor._top = -1
        self._top = self._best()

    def union(mut self, mut donor: Self) raises:
        """Transfer all entries, as meld does. O(1+log(n+m+1))."""
        self.meld(donor)

    def _best(self) -> Int:
        var best = -1
        for i in range(len(self._roots)):
            if self._roots[i] and (
                best < 0
                or self._roots[i].value()[].before(self._roots[best].value()[])
            ):
                best = i
        return best

    def peek(
        self,
    ) raises -> ref[self._roots[0].value()[].entry] MeldEntry[Self.T]:
        """Borrow the earliest minimum in O(1). Raise on empty."""
        if self._top < 0:
            raise Error("empty stable meld heap")
        return self._roots[self._top].value()[].entry

    def minimum(
        self,
    ) raises -> ref[self._roots[0].value()[].entry] MeldEntry[Self.T]:
        """Borrow the earliest minimum in O(1), as peek does."""
        return self.peek()

    def pop(mut self) raises -> MeldEntry[Self.T]:
        """Move out the earliest minimum in O(log(n+1)). Reject empty."""
        if self._top < 0:
            raise Error("empty stable meld heap")
        var rank = self._top
        var owner = self._roots[rank].take()
        var root = owner^.into_inner()
        while rank:
            rank -= 1
            var child = root.child.take()
            swap(child[].sibling, root.child)
            child[].offset += root.offset
            _ = self._carry(rank, child^)
        self._size -= 1
        while self._roots and not self._roots[len(self._roots) - 1]:
            _ = self._roots.pop()
        if not self._size:
            self._next = 0
        self._top = self._best()
        return root^.take_entry()

    def extract_min(mut self) raises -> MeldEntry[Self.T]:
        """Move out the earliest minimum, as pop does. O(log(n+1))."""
        return self.pop()
