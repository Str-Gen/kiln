"""Immutable range aggregates. See docs/blue1/persistent_segment_tree.md."""

from std.collections import ImmSpan
from std.memory import ArcPointer
from .monoid import Monoid


@fieldwise_init
struct _Node[T: Copyable & Deinitable](Movable):
    var aggregate: Self.T
    var left: Optional[ArcPointer[Self]]
    var right: Optional[ArcPointer[Self]]


struct PersistentSegmentTree[M: Monoid](Copyable, Movable, Sized):
    """Fixed-length snapshot over a pure ordered monoid with value semantics.

    Copy a root in O(1). Versions share immutable nodes. Releasing a root
    takes O(1 + number of newly unreferenced nodes). Assume constant-cost
    values and operations, including representable intermediate results.
    """

    comptime _Link = ArcPointer[_Node[Self.M.Value]]
    var _root: Optional[Self._Link]
    var _size: Int

    def __init__(out self):
        """Create an empty snapshot in O(1)."""
        self._root = None
        self._size = 0

    def __init__(out self, values: List[Self.M.Value]):
        """Copy the live values in O(n+1) time and storage. Empty is valid."""
        self = Self(Span(values))

    def __init__(out self, values: ImmSpan[Self.M.Value, _]):
        """Borrow for O(n+1) construction, O(n+1) space and O(log(n+2)) stack.
        """
        self = Self()
        self._size = len(values)
        if self._size:
            self._root = Self._build(values, 0, self._size)

    @staticmethod
    def _join(var left: Self._Link, var right: Self._Link) -> Self._Link:
        var value = Self.M.combine(
            left.ptr()[].aggregate, right.ptr()[].aggregate
        )
        return ArcPointer(_Node[Self.M.Value](value^, left^, right^))

    @staticmethod
    def _build(values: ImmSpan[Self.M.Value, _], a: Int, b: Int) -> Self._Link:
        if b - a == 1:
            return ArcPointer(_Node[Self.M.Value](values[a].copy(), None, None))
        var m = a + (b - a) // 2
        return Self._join(Self._build(values, a, m), Self._build(values, m, b))

    def __len__(self) -> Int:
        """Return the size, zero on empty input, in O(1)."""
        return self._size

    def aggregate_all(self) -> Self.M.Value:
        """Return the full aggregate or the identity when empty in O(1)."""
        if self._root:
            return self._root.value().ptr()[].aggregate.copy()
        return Self.M.identity()

    @staticmethod
    def _query(
        node: Self._Link, a: Int, b: Int, l: Int, r: Int
    ) -> Self.M.Value:
        ref cur = node.ptr()[]
        if a == l and r == b:
            return cur.aggregate.copy()
        var m = a + (b - a) // 2
        if r <= m:
            return Self._query(cur.left.value(), a, m, l, r)
        if l >= m:
            return Self._query(cur.right.value(), m, b, l, r)
        return Self.M.combine(
            Self._query(cur.left.value(), a, m, l, m),
            Self._query(cur.right.value(), m, b, m, r),
        )

    def query(self, start: Int, end: Int) raises -> Self.M.Value:
        """Return the ordered fold of [start,end), identity for empty.

        Require 0 <= start <= end <= n. O(log(n+2)) time and stack.
        """
        if start < 0 or end < start or end > self._size:
            raise Error("invalid persistent segment interval")
        if start == end:
            return Self.M.identity()
        return Self._query(self._root.value(), 0, self._size, start, end)

    def get(self, i: Int) raises -> Self.M.Value:
        """Copy item i in O(log(n+1)) time and stack. Require 0 <= i < n."""
        if i < 0 or i >= self._size:
            raise Error("invalid persistent segment index")
        return Self._query(self._root.value(), 0, self._size, i, i + 1)

    @staticmethod
    def _replace(
        node: Self._Link, a: Int, b: Int, i: Int, value: Self.M.Value
    ) -> Self._Link:
        if b - a == 1:
            return ArcPointer(_Node[Self.M.Value](value.copy(), None, None))
        ref cur = node.ptr()[]
        var m = a + (b - a) // 2
        if i < m:
            return Self._join(
                Self._replace(cur.left.value(), a, m, i, value),
                cur.right.value().copy(),
            )
        return Self._join(
            cur.left.value().copy(),
            Self._replace(cur.right.value(), m, b, i, value),
        )

    def updated(self, i: Int, value: Self.M.Value) raises -> Self:
        """Return a new version with a copy of value at i. Require 0 <= i < n.

        Keep this version unchanged. O(log(n+1)) time, stack and new nodes.
        """
        if i < 0 or i >= self._size:
            raise Error("invalid persistent segment index")
        var result = Self()
        result._size = self._size
        result._root = Self._replace(
            self._root.value(), 0, self._size, i, value
        )
        return result^
