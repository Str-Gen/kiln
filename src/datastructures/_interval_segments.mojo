"""Balanced storage behind the interval maps; see docs/interval-algebra.md."""

from .red_black_tree import RedBlackTree, _Link


trait IntervalValuePolicy:
    """Pure, non-raising associative combine with a two-sided identity.

    Value equality must be an equivalence respected by combine. Copies must
    be independent. combine(existing,incoming) preserves operand order;
    commutativity is optional. Identity-valued segments are never stored.
    """

    comptime Value: Copyable & Deinitable & Equatable

    @staticmethod
    def identity() -> Self.Value:
        ...

    @staticmethod
    def combine(existing: Self.Value, incoming: Self.Value) -> Self.Value:
        ...


@fieldwise_init
struct _Segment[
    T: Copyable & Deinitable & Comparable, V: Copyable & Deinitable
](Comparable, Copyable, Movable):
    """Nonempty [low,high) with one value, ordered by low."""

    var low: Self.T
    var high: Self.T
    var value: Self.V

    def __lt__(self, other: Self) -> Bool:
        return self.low < other.low

    def __eq__(self, other: Self) -> Bool:
        return self.low == other.low


def _starts_before[
    T: Copyable & Deinitable & Comparable, V: Copyable & Deinitable
](item: _Segment[T, V], key: T) -> Bool:
    return item.low < key


struct _SegmentTree[
    T: Copyable & Deinitable & Comparable, P: IntervalValuePolicy, join: Bool
](Copyable, Movable, Sized):
    """Disjoint nonidentity segments in a red-black tree keyed by low.

    With join, no two touching neighbors hold equal values. An edit costs
    O(log(s+1) + k) for s segments of which k meet or touch the edited range.
    """

    comptime Segment = _Segment[Self.T, Self.P.Value]

    # An edit may add or drop this many nodes one at a time. Beyond it, one
    # cut and join is cheaper and keeps the cost additive in k.
    comptime SINGLE_EDITS = 4

    var _tree: RedBlackTree[Self.Segment]

    def __init__(out self):
        self._tree = RedBlackTree[Self.Segment]()

    def __init__(out self, var pieces: List[Self.Segment]):
        """Take canonical ascending pieces in O(k+1)."""
        self._tree = Self._build(pieces^)

    @staticmethod
    def _build(var pieces: List[Self.Segment]) -> RedBlackTree[Self.Segment]:
        var count = len(pieces)
        pieces.reverse()

        def take() {mut pieces} -> Self.Segment:
            return pieces.pop()

        return RedBlackTree[Self.Segment]._bulk(count, take)

    def __len__(self) -> Int:
        return len(self._tree)

    @staticmethod
    def append(
        mut pieces: List[Self.Segment],
        low: Self.T,
        high: Self.T,
        value: Self.P.Value,
    ):
        """Add the next ascending piece; drop empty or identity pieces."""
        if not low < high or value == Self.P.identity():
            return
        comptime if Self.join:
            if len(pieces):
                ref last = pieces[len(pieces) - 1]
                if not last.high < low and last.value == value:
                    last.high = high.copy()
                    return
        pieces.append(Self.Segment(low.copy(), high.copy(), value.copy()))

    def at(self, link: _Link) -> ref[MutUntrackedOrigin] Self.Segment:
        """Borrow a live segment until the next mutation."""
        return self._tree._node(link)[].key

    def first(self) -> _Link:
        var current = self._tree._root
        while self._tree._child(current, False):
            current = self._tree._child(current, False)
        return current

    def next(self, link: _Link) -> _Link:
        return self._tree._successor(link)

    def _around(self, low: Self.T) -> Tuple[_Link, _Link]:
        # The last segment starting before low, and the one after it.
        var before: _Link = None
        var after: _Link = None
        var current = self._tree._root
        while current:
            if self.at(current).low < low:
                before = current
                current = self._tree._child(current, True)
            else:
                after = current
                current = self._tree._child(current, False)
        return (before, after)

    def _seek[touching: Bool](self, low: Self.T) -> _Link:
        # First segment ending after low, or also at low when touching.
        # Of those starting before low, only the last can still reach it.
        var (before, after) = self._around(low)
        if before:
            comptime if touching:
                if not self.at(before).high < low:
                    return before
            else:
                if low < self.at(before).high:
                    return before
        return after

    def seek(self, low: Self.T) -> _Link:
        """First segment ending after low, or null; O(log(s+1))."""
        return self._seek[False](low)

    def find(self, point: Self.T) -> _Link:
        """The segment containing point, or null; O(log(s+1))."""
        var current = self._tree._root
        var found: _Link = None
        while current:
            if point < self.at(current).low:
                current = self._tree._child(current, False)
            else:
                found = current
                current = self._tree._child(current, True)
        if found and point < self.at(found).high:
            return found
        return None

    def rewrite[
        mode: Int
    ](mut self, low: Self.T, high: Self.T, value: Self.P.Value):
        """Combine (0), assign (1) or erase (2) over a nonempty [low,high)."""
        var pieces = List[Self.Segment]()
        var start = self._seek[Self.join](low)
        var old = 0
        var cursor = low.copy()
        var link = start
        while link:
            ref item = self.at(link)
            comptime if Self.join:
                if high < item.low:
                    break
            else:
                if not item.low < high:
                    break
            if not low < item.high:
                Self.append(pieces, item.low, item.high, item.value)
            elif not item.low < high:
                comptime if mode != 2:
                    Self.append(pieces, cursor, high, value)
                cursor = high.copy()
                Self.append(pieces, item.low, item.high, item.value)
            else:
                if item.low < low:
                    Self.append(pieces, item.low, low, item.value)
                var begin = low.copy()
                if begin < item.low:
                    begin = item.low.copy()
                var end = high.copy()
                if item.high < end:
                    end = item.high.copy()
                comptime if mode != 2:
                    Self.append(pieces, cursor, begin, value)
                comptime if mode == 0:
                    var combined = Self.P.combine(item.value, value)
                    Self.append(pieces, begin, end, combined)
                elif mode == 1:
                    Self.append(pieces, begin, end, value)
                cursor = end.copy()
                if high < item.high:
                    Self.append(pieces, high, item.high, item.value)
            old += 1
            link = self.next(link)
        comptime if mode != 2:
            Self.append(pieces, cursor, high, value)
        self._replace(start, old, pieces^)

    def _replace(
        mut self, start: _Link, old: Int, var pieces: List[Self.Segment]
    ):
        # Put pieces where old consecutive segments from start were. Reuse
        # their nodes in place, so most edits do not restructure the tree.
        var new = len(pieces)
        if new < old:
            # Drop the surplus tail first, while the tree is still sorted.
            # That leaves the links and records of earlier nodes alone.
            var link = start
            for _ in range(new):
                link = self.next(link)
            self._drop(link, old - new)
        pieces.reverse()
        var link = start
        for _ in range(min(old, new)):
            self.at(link) = pieces.pop()
            link = self.next(link)
        if len(pieces) <= Self.SINGLE_EDITS:
            while len(pieces):
                _ = self._tree.insert(pieces.pop())
            return
        pieces.reverse()
        var size = len(self) + len(pieces)
        var rest = self._tree._cut[_starts_before[Self.T, Self.P.Value]](
            pieces[0].low
        )
        self._tree._concat(Self._build(pieces^))
        self._tree._concat(rest^)
        self._tree._size = size

    def _drop(mut self, first: _Link, count: Int):
        # Remove count consecutive segments beginning with first.
        var low = self.at(first).low.copy()
        if count <= Self.SINGLE_EDITS:
            for _ in range(count):
                # A removal can move the next record to another node, so
                # look every victim up again.
                self._tree._remove_link(self._around(low)[1])
            return
        var size = len(self) - count
        var stop = first
        for _ in range(count):
            stop = self.next(stop)
        var run = self._tree._cut[_starts_before[Self.T, Self.P.Value]](low)
        if stop:
            var end = run._node(stop)[].key.low.copy()
            self._tree._concat(
                run._cut[_starts_before[Self.T, Self.P.Value]](end)
            )
        self._tree._size = size

    def segments(self) -> List[Self.Segment]:
        """Copy every segment in ascending order, O(s+1)."""
        var result = List[Self.Segment](capacity=len(self))
        var link = self.first()
        while link:
            result.append(self.at(link).copy())
            link = self.next(link)
        return result^

    def clipped(self, low: Self.T, high: Self.T) -> Self:
        """Restrict to [low,high) in O(log(s+1) + k) for k overlaps."""
        var pieces = List[Self.Segment]()
        var link = self.seek(low)
        while link:
            ref item = self.at(link)
            if not item.low < high:
                break
            var begin = item.low.copy()
            if begin < low:
                begin = low.copy()
            var end = item.high.copy()
            if high < end:
                end = high.copy()
            Self.append(pieces, begin, end, item.value)
            link = self.next(link)
        return Self(pieces^)

    def _event(self, link: _Link, active: Bool) -> Self.T:
        # The next boundary: an end inside a segment, otherwise a start.
        if active:
            return self.at(link).high.copy()
        return self.at(link).low.copy()

    def combined(self, other: Self) -> Self:
        """Sweep both boundary streams in O(s+t+1), keeping operand order."""
        if len(self) == 0:
            return other.copy()
        if len(other) == 0:
            return self.copy()
        var pieces = List[Self.Segment]()
        var a = self.first()
        var b = other.first()
        var in_a = False
        var in_b = False
        var position = self.at(a).low.copy()
        if other.at(b).low < position:
            position = other.at(b).low.copy()
        while a or b:
            # Consume all starts/ends at this position, including adjacent runs.
            while a and not position < self._event(a, in_a):
                if in_a:
                    a = self.next(a)
                in_a = not in_a
            while b and not position < other._event(b, in_b):
                if in_b:
                    b = other.next(b)
                in_b = not in_b
            if not a and not b:
                break
            var next: Self.T
            if a:
                next = self._event(a, in_a)
                if b:
                    var event = other._event(b, in_b)
                    if event < next:
                        next = event^
            else:
                next = other._event(b, in_b)
            if in_a and in_b:
                var value = Self.P.combine(self.at(a).value, other.at(b).value)
                Self.append(pieces, position, next, value)
            elif in_a:
                Self.append(pieces, position, next, self.at(a).value)
            elif in_b:
                Self.append(pieces, position, next, other.at(b).value)
            position = next^
        return Self(pieces^)

    def clear(mut self):
        self._tree.clear()

    def validate(self) -> Bool:
        """Check sorted, disjoint, nonidentity, maximally joined; O(s+1)."""
        var link = self.first()
        while link:
            ref item = self.at(link)
            if not item.low < item.high or item.value == Self.P.identity():
                return False
            var after = self.next(link)
            if after:
                ref follower = self.at(after)
                if follower.low < item.high:
                    return False
                comptime if Self.join:
                    if (
                        not item.high < follower.low
                        and item.value == follower.value
                    ):
                        return False
            link = after
        return True
