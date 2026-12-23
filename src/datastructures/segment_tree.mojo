"""Scalar iterative segment tree; see docs/iterative-segment-tree.md."""
from std.collections import ImmSpan, Span
from std.sys import size_of
from .monoid import Monoid, IdempotentMonoid, IntSum, IntMin, IntMax


struct SegmentTree[M: Monoid](Copyable, Movable, Sized):
    """Fixed-length owning snapshot, parameterized by a compile-time monoid.

    Leaves are padded to a power of two with identities. Each internal node
    combines its left child before its right child. Get and aggregate methods
    copy by default and offer read-only borrows. Bounds assume constant-cost
    values and policy operations. Storage/build/copy/reset are O(n+1),
    get/all are O(1), and set/query are O(log(n+1)) worst-case.
    """

    var _nodes: List[Self.M.Value]
    var _size: Int
    var _base: Int

    def __init__(out self):
        """Construct an empty tree in O(1); its aggregate is the identity."""
        self._size = 0
        self._base = 1
        self._nodes = List[Self.M.Value](length=2, fill=Self.M.identity())

    def __init__(out self, values: List[Self.M.Value]) raises:
        """Borrow a list and build a snapshot in O(n+1); empty supported."""
        self = Self(Span(values))

    def __init__(out self, values: ImmSpan[Self.M.Value, _]) raises:
        """Copy values and build bottom-up in O(n+1) time and space.

        Input is borrowed and unchanged, including empty input. Reject sizes
        whose padded storage count or byte size cannot fit in a signed Int.
        Allocation failure follows stdlib List behavior.
        """
        self._size = len(values)
        self._base = 1
        comptime MAX_INT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
        while self._base < self._size:
            if self._base > MAX_INT // 4:
                raise Error("segment tree is too large")
            self._base *= 2
        var slots = 2 * self._base
        comptime if size_of[Self.M.Value]() > 0:
            if slots > MAX_INT // size_of[Self.M.Value]():
                raise Error("segment tree allocation is too large")
        self._nodes = List[Self.M.Value](length=slots, fill=Self.M.identity())
        for i in range(self._size):
            self._nodes[self._base + i] = values[i].copy()
        self._rebuild()

    def __len__(self) -> Int:
        """Return the fixed number of logical values in O(1)."""
        return self._size

    def _rebuild(mut self):
        for node in range(self._base - 1, 0, -1):
            self._nodes[node] = Self.M.combine(
                self._nodes[2 * node], self._nodes[2 * node + 1]
            )

    def _check_index(self, index: Int) raises:
        if index < 0 or index >= self._size:
            raise Error("segment tree index out of range")

    def get(self, index: Int) raises -> Self.M.Value:
        """Return an independent leaf copy in O(1); require 0 <= index < n."""
        return self.get_ref(index).copy()

    def get_ref(self, index: Int) raises -> ref[self._nodes[0]] Self.M.Value:
        """Borrow a leaf read-only in O(1); require 0 <= index < n.

        Finish using the reference before mutating, moving or destroying the tree.
        """
        self._check_index(index)
        return self._nodes[self._base + index]

    def set(mut self, index: Int, value: Self.M.Value) raises:
        """Copy value into one leaf and repair ancestors in O(log(n+1)).

        Require 0 <= index < n. Invalid indices raise before mutation. The
        borrowed input and all previously returned copies remain unchanged.
        """
        self._check_index(index)
        var node = self._base + index
        self._nodes[node] = value.copy()
        node //= 2
        while node > 0:
            self._nodes[node] = Self.M.combine(
                self._nodes[2 * node], self._nodes[2 * node + 1]
            )
            node //= 2

    def query(self, start: Int, end: Int) raises -> Self.M.Value:
        """Return ordered aggregate of [start,end) in O(log(n+1)).

        Require 0 <= start <= end <= n; otherwise raise. Empty ranges return
        identity, including [0,0) on an empty tree. No mutation. Constant extra
        aggregate slots; policy allocation/copy costs are additional.
        """
        if start < 0 or end < start or end > self._size:
            raise Error("invalid segment tree range")
        var left = start + self._base
        var right = end + self._base
        var prefix = Self.M.identity()
        var suffix = Self.M.identity()
        while left < right:
            if left % 2 != 0:
                prefix = Self.M.combine(prefix, self._nodes[left])
                left += 1
            if right % 2 != 0:
                right -= 1
                suffix = Self.M.combine(self._nodes[right], suffix)
            left //= 2
            right //= 2
        return Self.M.combine(prefix, suffix)

    def max_right(
        self, start: Int, accept: Some[def(Self.M.Value) -> Bool]
    ) raises -> Int:
        """Find the largest end with accept(query(start,end)) in O(log(n+1)).

        Borrow the tree. Reject starts outside [0,n] and predicates false
        on identity. An empty suffix returns n. Require a deterministic
        predicate that stays false on extension. O(1) temporary aggregate
        slots. Costs exclude policy and predicate work. See D65.
        """
        if start < 0 or start > self._size:
            raise Error("invalid segment tree search start")
        var prefix = Self.M.identity()
        if not accept(prefix):
            raise Error("segment search must accept the identity")
        if start == self._size:
            return start
        var node = self._base + start
        while True:
            # Climb through left children to the widest aligned block.
            while node % 2 == 0:
                node //= 2
            var extended = Self.M.combine(prefix, self._nodes[node])
            if not accept(extended):
                # The first failing leaf is in this block. Only commit
                # a left half when the failing leaf is on its right.
                while node < self._base:
                    node *= 2
                    var left = Self.M.combine(prefix, self._nodes[node])
                    if accept(left):
                        prefix = left^
                        node += 1
                return node - self._base
            prefix = extended^
            node += 1
            if (node & (node - 1)) == 0:
                return self._size

    def aggregate_all(self) -> Self.M.Value:
        """Return an independent root copy in O(1), or identity when empty."""
        return self.aggregate_all_ref().copy()

    def aggregate_all_ref(self) -> ref[self._nodes[0]] Self.M.Value:
        """Borrow the root read-only in O(1), or the stored identity when empty.

        Finish using the reference before mutating, moving or destroying the tree.
        """
        return self._nodes[1]

    def reset(mut self, value: Self.M.Value):
        """Fill all logical leaves with copies of value and rebuild in O(n+1).

        Preserve length and identity padding; empty trees stay empty. Borrow
        value without consuming it. Previously returned copies remain valid.
        """
        for i in range(self._size):
            self._nodes[self._base + i] = value.copy()
        self._rebuild()

    def reset(mut self):
        """Reset every logical value to identity in O(n+1); preserve length."""
        self.reset(Self.M.identity())
