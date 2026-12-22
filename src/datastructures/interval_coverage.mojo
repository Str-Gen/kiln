"""Multiplicity-aware interval union length. See docs/blue1/interval_coverage.md."""

from std.sys import size_of
from ._compressed_fenwick import _unique_coordinates, _coordinate_rank
from .lexicographic_index import CompositeKey
from .ordered_map import OrderedMap

comptime _Wide = SIMD[DType.int128, 1]
comptime _Pair = CompositeKey[Int, Int]


@fieldwise_init
struct _Coverage(ImplicitlyCopyable):
    var cover: UInt64
    var length: UInt64


struct IntervalCoverage(Copyable, Movable, Sized):
    """Own a fixed endpoint grid and the multiset of nonempty intervals.

    For m distinct endpoints and a distinct active intervals, storage
    and independent copy cost O(1+m+a). No views escape. Pointwise
    multiplicity is not a substitute for exact interval membership.
    """

    var _keys: List[Int]
    var _tree: List[_Coverage]
    var _active: OrderedMap[_Pair, UInt64]
    var _total: UInt64

    def __init__(out self, endpoints: List[Int]) raises:
        """Borrow k endpoints. O(1+k log(k+1)) build, O(k+1) scratch.

        Start empty. Empty and repeated endpoints are valid. Reject
        unrepresentable temporary and permanent storage sizes.
        """
        var n = len(endpoints)
        if n > Int.max // size_of[Int]():
            raise Error("endpoint list exceeds storage")
        var tmp = List[Int](capacity=n)
        tmp.extend(Span(endpoints))
        var keys = _unique_coordinates(tmp^)
        var spans = max(0, len(keys) - 1)
        if spans > Int.max // (4 * size_of[_Coverage]()):
            raise Error("interval coverage tree exceeds storage")
        self._keys = List[Int](capacity=len(keys))
        self._keys.extend(Span(keys))
        self._tree = List[_Coverage](length=4 * spans, fill=_Coverage(0, 0))
        self._active = OrderedMap[_Pair, UInt64]()
        self._total = 0

    def __len__(self) -> Int:
        """Number of distinct active nonempty intervals, zero initially. O(1).
        """
        return len(self._active)

    def covered_length(self) -> UInt64:
        """Union length in O(1), zero for no coverage."""
        if len(self._tree) == 0:
            return 0
        return self._tree[1].length

    def total_copies(self) -> UInt64:
        """Total active multiplicity in O(1), zero initially."""
        return self._total

    def _index(self, x: Int) raises -> Int:
        var i = _coordinate_rank(self._keys, x)
        if i == len(self._keys) or self._keys[i] != x:
            raise Error("undeclared interval endpoint")
        return i

    def _key(self, low: Int, high: Int) raises -> _Pair:
        if high < low:
            raise Error("inverted coverage interval")
        return _Pair(self._index(low), self._index(high))

    def _count(self, key: _Pair) -> UInt64:
        var count = self._active.get(key)
        if count:
            return count.value()
        return 0

    def multiplicity(self, low: Int, high: Int) raises -> UInt64:
        """Count exact [low,high) copies. Empty and absent intervals give zero.

        Require ordered declared endpoints. O(1+log(m+1)+log(a+1)) time.
        """
        return self._count(self._key(low, high))

    def _update[
        adding: Bool
    ](mut self, pos: Int, l: Int, r: Int, a: Int, b: Int, copies: UInt64):
        if a <= l and r <= b:
            comptime if adding:
                self._tree[pos].cover += copies
            else:
                self._tree[pos].cover -= copies
        else:
            var mid = l + (r - l) // 2
            if a < mid:
                self._update[adding](2 * pos, l, mid, a, b, copies)
            if mid < b:
                self._update[adding](2 * pos + 1, mid, r, a, b, copies)

        # Descendants retain their own contributions while covered.
        if self._tree[pos].cover:
            self._tree[pos].length = UInt64(
                _Wide(self._keys[r]) - _Wide(self._keys[l])
            )
        elif l + 1 == r:
            self._tree[pos].length = 0
        else:
            self._tree[pos].length = (
                self._tree[pos * 2].length + self._tree[pos * 2 + 1].length
            )

    def add(mut self, low: Int, high: Int, copies: UInt64 = 1) raises:
        """Insert copies of [low,high) with ordered declared endpoints.

        Empty ranges and zero copies are no-ops after validation. Reject
        total overflow before mutation. O(1+log(m+1)+log(a+1)) time.
        """
        var key = self._key(low, high)
        if low == high or not copies:
            return
        if copies > UInt64.max - self._total:
            raise Error("interval multiplicity overflow")
        var count = self._count(key)
        if not count and len(self) == Int.max:
            raise Error("too many distinct intervals")
        _ = self._active.insert_or_assign(key.copy(), count + copies)
        self._total += copies
        self._update[True](
            1, 0, len(self._keys) - 1, key.first, key.second, copies
        )

    def remove(mut self, low: Int, high: Int, copies: UInt64 = 1) raises:
        """Remove exact [low,high) copies with ordered declared endpoints.

        Empty ranges and zero copies are no-ops after validation. Reject
        missing copies before mutation. O(1+log(m+1)+log(a+1)) time.
        """
        var key = self._key(low, high)
        if low == high or not copies:
            return
        var count = self._count(key)
        if count < copies:
            raise Error("insufficient interval multiplicity")
        if count == copies:
            _ = self._active.remove(key)
        else:
            _ = self._active.insert_or_assign(key.copy(), count - copies)
        self._total -= copies
        self._update[False](
            1, 0, len(self._keys) - 1, key.first, key.second, copies
        )
