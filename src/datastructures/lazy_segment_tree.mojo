"""Ordered range aggregates with composable deferred range updates."""
from std.collections import ImmSpan, Span
from .segment_tree import Monoid
from std.sys import size_of


trait LazyAction(Monoid):
    """Monoid with a pure non-raising action; see docs/range-queries.md.

    compose(newer,older) applies older first, then newer. Mapping must
    distribute over ordered combine with the respective segment lengths.
    Compiler checks signatures, not laws. Copies must be independent values.
    """

    comptime Update: Copyable & Deinitable

    @staticmethod
    def identity_update() -> Self.Update:
        ...

    @staticmethod
    def compose(newer: Self.Update, older: Self.Update) -> Self.Update:
        ...

    @staticmethod
    def apply(
        update: Self.Update, value: Self.Value, length: Int
    ) -> Self.Value:
        ...


struct LazySegmentTree[A: LazyAction](Copyable, Movable, Sized):
    """Fixed-size owning snapshot with O(log(n+1)) range updates/queries.

    Build, copy, destruction and storage are O(n+1); move O(1). Recursive
    operations use O(log(n+1)) stack. Bounds assume constant policy/value
    costs. Query/get may push deferred updates, changing representation only.
    Inputs are borrowed. Queries return independent values; the stored root
    aggregate can also be borrowed read-only.
    """

    var _nodes: List[Self.A.Value]
    var _pending: List[Optional[Self.A.Update]]
    var _size: Int
    var _base: Int

    def __init__(out self, values: List[Self.A.Value]) raises:
        """Borrow a list and build a snapshot in O(n+1); empty supported."""
        self = Self(Span(values))

    def __init__(out self, values: ImmSpan[Self.A.Value, _]) raises:
        """Copy input and build in O(n+1); empty supported, oversize rejected.
        """
        self._size = len(values)
        self._base = 1
        comptime MAX_INT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
        while self._base < self._size:
            if self._base > MAX_INT // 4:
                raise Error("lazy segment tree is too large")
            self._base *= 2
        var slots = 2 * self._base
        comptime SLOT_SIZE = max(
            size_of[Self.A.Value](), size_of[Optional[Self.A.Update]]()
        )
        comptime if SLOT_SIZE > 0:
            if slots > MAX_INT // SLOT_SIZE:
                raise Error("lazy segment tree allocation is too large")
        self._nodes = List[Self.A.Value](length=slots, fill=Self.A.identity())
        self._pending = List[Optional[Self.A.Update]](length=slots, fill=None)
        for i in range(self._size):
            self._nodes[self._base + i] = values[i].copy()
        for node in range(self._base - 1, 0, -1):
            self._pull(node)

    def __len__(self) -> Int:
        """Return fixed logical length in O(1)."""
        return self._size

    def _pull(mut self, node: Int):
        self._nodes[node] = Self.A.combine(
            self._nodes[2 * node], self._nodes[2 * node + 1]
        )

    def _apply(mut self, node: Int, length: Int, update: Self.A.Update):
        self._nodes[node] = Self.A.apply(update, self._nodes[node], length)
        if node < self._base:
            if self._pending[node]:
                self._pending[node] = Self.A.compose(
                    update, self._pending[node].value()
                )
            else:
                self._pending[node] = update.copy()

    def _push(mut self, node: Int, length: Int):
        if self._pending[node]:
            var update = self._pending[node].take()
            self._apply(2 * node, length // 2, update)
            self._apply(2 * node + 1, length // 2, update)

    def _check_range(self, start: Int, end: Int) raises:
        if start < 0 or end < start or end > self._size:
            raise Error("invalid lazy segment tree range")

    def update(mut self, start: Int, end: Int, change: Self.A.Update) raises:
        """Apply borrowed change to [start,end) in O(log(n+1)).

        Require 0 <= start <= end <= n; invalid ranges raise before mutation.
        Empty ranges do nothing. Composition applies earlier updates first.
        """
        self._check_range(start, end)
        if start != end:
            self._update(1, 0, self._base, start, end, change)

    def _update(
        mut self,
        node: Int,
        low: Int,
        high: Int,
        start: Int,
        end: Int,
        change: Self.A.Update,
    ):
        if end <= low or high <= start:
            return
        if start <= low and high <= end:
            self._apply(node, high - low, change)
            return
        self._push(node, high - low)
        var mid = low + (high - low) // 2
        self._update(2 * node, low, mid, start, end, change)
        self._update(2 * node + 1, mid, high, start, end, change)
        self._pull(node)

    def query(mut self, start: Int, end: Int) raises -> Self.A.Value:
        """O(log(n+1)) owned aggregate of [start,end); empty gives identity.

        Require 0 <= start <= end <= n; invalid raises before mutation.
        May push lazy tags; logical values and earlier returned copies survive.
        """
        self._check_range(start, end)
        if start == end:
            return Self.A.identity()
        return self._query(1, 0, self._base, start, end)

    def _query(
        mut self,
        node: Int,
        low: Int,
        high: Int,
        start: Int,
        end: Int,
    ) -> Self.A.Value:
        if end <= low or high <= start:
            return Self.A.identity()
        if start <= low and high <= end:
            return self._nodes[node].copy()
        self._push(node, high - low)
        var mid = low + (high - low) // 2
        var left = self._query(2 * node, low, mid, start, end)
        var right = self._query(2 * node + 1, mid, high, start, end)
        return Self.A.combine(left, right)

    def get(mut self, index: Int) raises -> Self.A.Value:
        """O(log(n+1)) owned leaf copy; invalid index raises before mutation."""
        if index < 0 or index >= self._size:
            raise Error("lazy segment tree index out of range")
        return self.query(index, index + 1)

    def aggregate_all(self) -> Self.A.Value:
        """O(1) owned aggregate, identity when empty; no representation change.
        """
        return self.aggregate_all_ref().copy()

    def aggregate_all_ref(self) -> ref[self._nodes[0]] Self.A.Value:
        """Borrow the root read-only in O(1), or the stored identity when empty.

        Finish using the reference before querying, updating, moving or
        destroying the tree.
        """
        return self._nodes[1]


@fieldwise_init
struct AffineUpdate(Copyable, Movable):
    """Transform each integer x to multiplier*x + offset.

    (1,d) adds d; (0,v) assigns v; (m,0) multiplies by m.
    Require representable intermediate arithmetic, including composed tags.
    """

    var multiplier: Int
    var offset: Int


struct IntAffineSum(LazyAction):
    """Range affine updates and sums; all intermediate Int math must fit."""

    comptime Value = Int
    comptime Update = AffineUpdate

    @staticmethod
    def identity() -> Int:
        return 0

    @staticmethod
    def combine(left: Int, right: Int) -> Int:
        return left + right

    @staticmethod
    def identity_update() -> AffineUpdate:
        return AffineUpdate(1, 0)

    @staticmethod
    def compose(newer: AffineUpdate, older: AffineUpdate) -> AffineUpdate:
        return AffineUpdate(
            newer.multiplier * older.multiplier,
            newer.multiplier * older.offset + newer.offset,
        )

    @staticmethod
    def apply(update: AffineUpdate, value: Int, length: Int) -> Int:
        return update.multiplier * value + update.offset * length
