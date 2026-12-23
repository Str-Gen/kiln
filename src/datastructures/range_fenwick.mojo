"""Checked range additions and sums. See docs/blue1/range_fenwick.md."""

from std.sys import size_of

comptime _Wide = SIMD[DType.int128, 1]
comptime _Exact = SIMD[DType.int256, 1]


def _fits(x: _Wide) -> Bool:
    return _Wide(Int64.min) <= x <= _Wide(Int64.max)


def _answer(x: _Exact) raises -> Int64:
    if x < _Exact(Int64.min) or x > _Exact(Int64.max):
        raise Error("range sum exceeds Int64")
    return Int64(x)


struct RangeFenwick(Copyable, Movable, Sized):
    """Own Fenwick cells for differences and first moments.

    Independent copies and storage cost O(n+1). The coefficient
    invariant concerns stored blocks. Individual logical values
    and prefixes may exceed Int64 until requested. No views escape.
    """

    var _changes: List[Int64]
    var _moments: List[Int64]

    def __init__(out self, count: Int = 0) raises:
        """Create count zeros in O(n+1). Reject invalid allocation sizes."""
        if count < 0 or count > Int.max // size_of[Int64]():
            raise Error("invalid range Fenwick size")
        self._changes = List[Int64](length=count, fill=0)
        self._moments = List[Int64](length=count, fill=0)

    def __init__(out self, values: List[Int64]) raises:
        """Build from borrowed values in O(n+1) time and space.

        Reject unrepresentable temporary storage, differences, index
        products and final cells. Empty input is valid.
        """
        var n = len(values)
        if n > Int.max // size_of[_Wide]():
            raise Error("range Fenwick workspace too large")
        var changes = List[Int64](capacity=n)
        var moments = List[Int64](capacity=n)
        var prefixes = List[_Wide](capacity=n)
        var total = _Wide(0)
        var prev = _Wide(0)
        for i in range(n):
            var x = _Wide(values[i])
            var delta = x - prev
            var product = _Wide(i) * delta
            if not _fits(delta) or not _fits(product):
                raise Error("range Fenwick coefficient overflow")
            prev = x
            prefixes.append(total)
            total += product
            var lo = i & (i + 1)
            var change = x - (_Wide(values[lo - 1]) if lo else _Wide(0))
            var moment = total - prefixes[lo]
            if not _fits(change) or not _fits(moment):
                raise Error("range Fenwick block overflow")
            changes.append(Int64(change))
            moments.append(Int64(moment))
        self._changes = changes^
        self._moments = moments^

    def __len__(self) -> Int:
        """Read the fixed size, including zero, in O(1)."""
        return len(self._changes)

    def _check(self, start: Int, end: Int) raises:
        if start < 0 or start > end or end > len(self):
            raise Error("invalid range Fenwick interval")

    def _edit[write: Bool](mut self, start: Int, end: Int, delta: _Wide) raises:
        # Merge the two strictly increasing ancestor paths. Once joined
        # their changes cancel, but the two moments usually do not.
        var a = start
        var b = end
        var n = len(self)
        while a < n or b < n:
            var i = min(a, b)
            var change = _Wide(self._changes[i])
            var moment = _Wide(self._moments[i])
            if i == a:
                change += delta
                moment += _Wide(start) * delta
                a |= a + 1
            if i == b:
                change -= delta
                moment -= _Wide(end) * delta
                b |= b + 1
            comptime if write:
                self._changes[i] = Int64(change)
                self._moments[i] = Int64(moment)
            else:
                if not _fits(change) or not _fits(moment):
                    raise Error("range Fenwick block overflow")

    def add(mut self, start: Int, end: Int, delta: Int64) raises:
        """Add to [start,end) in O(log(n+1)) with O(1) scratch.

        Require 0 <= start <= end <= n. Empty does nothing. Reject
        overflow in either endpoint coefficient or final cell before
        writing. No constraint on unqueried logical point sums.
        """
        self._check(start, end)
        if start == end or not delta:
            return
        var d = _Wide(delta)
        if not _fits(_Wide(start) * d) or (
            end < len(self) and (not _fits(-d) or not _fits(-_Wide(end) * d))
        ):
            raise Error("range Fenwick update coefficient overflow")
        self._edit[False](start, end, d)
        self._edit[True](start, end, d)

    def _prefix(self, end: Int) -> _Exact:
        var change = _Wide(0)
        var moment = _Wide(0)
        var i = end
        while i:
            change += _Wide(self._changes[i - 1])
            moment += _Wide(self._moments[i - 1])
            i &= i - 1
        return _Exact(end) * _Exact(change) - _Exact(moment)

    def prefix_sum(self, end: Int) raises -> Int64:
        """Read [0,end) in O(log(n+1)). Reject invalid end or overflow."""
        self._check(0, end)
        return _answer(self._prefix(end))

    def range_sum(self, start: Int, end: Int) raises -> Int64:
        """Read [start,end) in O(log(n+1)) with O(1) scratch.

        Require 0 <= start <= end <= n. Empty gives zero. Reject a
        difference outside Int64 even if its two prefixes fit.
        """
        self._check(start, end)
        return _answer(self._prefix(end) - self._prefix(start))
