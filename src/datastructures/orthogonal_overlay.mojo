"""Exact regularized orthogonal sets. See docs/orthogonal-overlay.md."""

from std.collections import ImmSpan
from std.sys import size_of
from ._compressed_fenwick import _unique_coordinates
from .bounds import upper_bound
from .convex_hull import IntPoint
from .interval_set import IntervalRange, IntervalSet
from .point_in_polygon import PointLocation
from .rectangle_union import IntRect, _Event, _update

comptime _Limit = 1000000000
comptime _Length = SIMD[DType.uint128, 1]
# Bisect a section this many times longer than the other instead of merging.
comptime _Search = 8


enum OrthogonalError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid bounded input or workspace too large to represent."""

    case coordinate_out_of_range
    case short_ring
    case diagonal_edge
    case reversed_rectangle
    case storage_bounds


def _check(x: Int, y: Int) raises OrthogonalError:
    if x < -_Limit or x > _Limit or y < -_Limit or y > _Limit:
        raise OrthogonalError.coordinate_out_of_range


@fieldwise_init
struct _Strip(ImplicitlyCopyable):
    var left: Int
    var right: Int
    var start: Int
    var stop: Int
    var height: Int


@fieldwise_init
struct _Toggle(ImplicitlyCopyable):
    var x: Int
    var y: Int


def _before(a: _Toggle, b: _Toggle) -> Bool:
    return a.x < b.x or (a.x == b.x and a.y < b.y)


trait _Rule:
    """Membership for the two active sections. Both empty must give false."""

    @staticmethod
    def inside(a: Bool, b: Bool) -> Bool:
        ...


struct _Join(_Rule):
    @staticmethod
    def inside(a: Bool, b: Bool) -> Bool:
        return a or b


struct _Both(_Rule):
    @staticmethod
    def inside(a: Bool, b: Bool) -> Bool:
        return a and b


struct _Subtract(_Rule):
    @staticmethod
    def inside(a: Bool, b: Bool) -> Bool:
        return a and not b


struct _Parity(_Rule):
    @staticmethod
    def inside(a: Bool, b: Bool) -> Bool:
        return a != b


def _merge[
    R: _Rule
](a: ImmSpan[Int, _], b: ImmSpan[Int, _], mut result: List[Int]):
    # Consume equal ordinates together. Emit an endpoint exactly when
    # crossing this ordinate changes membership in the result.
    result.clear()
    var i = 0
    var j = 0
    var active = False
    while i < len(a) or j < len(b):
        var x = a[i] if i < len(a) else Int.max
        var y = b[j] if j < len(b) else Int.max
        i += Int(x <= y)
        j += Int(y <= x)
        var live = R.inside(Bool(i & 1), Bool(j & 1))
        if live != active:
            result.append(min(x, y))
            active = live


def _collect(
    ys: List[Int],
    lengths: List[Int],
    node: Int,
    lo: Int,
    hi: Int,
    mut edges: List[Int],
):
    if not lengths[node]:
        return
    if lengths[node] == ys[hi] - ys[lo]:
        if len(edges) and edges[len(edges) - 1] == ys[lo]:
            edges[len(edges) - 1] = ys[hi]
        else:
            edges.append(ys[lo])
            edges.append(ys[hi])
        return
    var mid = lo + (hi - lo) // 2
    _collect(ys, lengths, 2 * node, lo, mid, edges)
    _collect(ys, lengths, 2 * node + 1, mid, hi, edges)


def _opens_first(a: _Event, b: _Event) -> Bool:
    # Each event has nonzero delta. Additions come first within one x.
    return a.x < b.x or (a.x == b.x and a.delta > b.delta)


def _covers(a: ImmSpan[Int, _], b: ImmSpan[Int, _]) -> Bool:
    # Nonempty sections. With one continuous range the two extrema
    # suffice, even when the covered section has arbitrary holes.
    return len(a) == 2 and a[0] <= b[0] and b[len(b) - 1] <= a[1]


def _common[first: Bool = False](a: ImmSpan[Int, _], b: ImmSpan[Int, _]) -> Int:
    var i = 0
    var j = 0
    var length = 0
    while i < len(a) and j < len(b):
        var lo = max(a[i], b[j])
        var hi = min(a[i + 1], b[j + 1])
        if lo < hi:
            comptime if first:
                return 1
            else:
                length += hi - lo
        if a[i + 1] == hi:
            i += 2
        if b[j + 1] == hi:
            j += 2
    return length


@fieldwise_init
struct _Section[e: ImmOrigin, b: ImmOrigin](ImplicitlyCopyable):
    # Nonempty y ranges of one strip, and for each the length below it.
    var edges: ImmSpan[Int, Self.e]
    var below: ImmSpan[Int, Self.b]
    var height: Int

    def _length(self, y: Int, k: Int) -> Int:
        # Covered length under y, the first ordinate to have k at or below.
        if k & 1:
            return self.below[k // 2] + y - self.edges[k - 1]
        return self.below[k // 2] if k < len(self.edges) else self.height

    def common[first: Bool](self, few: ImmSpan[Int, _]) -> Int:
        # Locate each range of few by bisection, resuming after the last.
        var length = 0
        var k = 0
        for j in range(0, len(few), 2):
            var lo = few[j]
            var hi = few[j + 1]
            k += upper_bound(self.edges[k:], lo)
            comptime if first:
                if k & 1 or (k < len(self.edges) and self.edges[k] < hi):
                    return 1
            else:
                length -= self._length(lo, k)
                k += upper_bound(self.edges[k:], hi)
                length += self._length(hi, k)
        return length


struct OrthogonalPolygonSet(Copyable, Equatable, Movable):
    """A canonical union of integer-coordinate vertical strips.

    Own disjoint strips and their packed half-open y intervals.
    Copy and storage O(1+r) for r output rectangles. Move O(1).
    No input mutation. Coordinates must lie within ±10^9.
    """

    var _strips: List[_Strip]
    var _edges: List[Int]
    # For each pair of edges, the length covered below it in its strip.
    var _below: List[Int]
    var _area: Int

    def __init__(out self):
        """Construct an empty set in O(1)."""
        self._strips = List[_Strip]()
        self._edges = List[Int]()
        self._below = List[Int]()
        self._area = 0

    def __init__(out self, rings: List[List[IntPoint]]) raises OrthogonalError:
        """Fill closed rectilinear walks by parity. Empty input is empty.

        Borrow at least four points per ring. Close implicitly. Zero
        edges and repeated points are allowed. Orientation is immaterial.
        For n points and r stored rectangles use O(1+n log(1+n)+r)
        work and O(1+n+r) storage.
        """
        var events = List[_Toggle]()
        var budget = Int.max // size_of[_Toggle]() // 4
        for ring in rings:
            if len(ring) < 4:
                raise OrthogonalError.short_ring
            if len(ring) > budget:
                raise OrthogonalError.storage_bounds
            budget -= len(ring)
            var x = ring[len(ring) - 1].x
            var y = ring[len(ring) - 1].y
            for point in ring:
                _check(point.x, point.y)
                if point.y != y:
                    if point.x != x:
                        raise OrthogonalError.diagonal_edge
                    events.append(_Toggle(x, y))
                    events.append(_Toggle(x, point.y))
                x = point.x
                y = point.y
        sort[stable=True](events, _before)
        var result = Self()
        var active = List[Int]()
        var changed = List[Int]()
        var work = List[Int]()
        var last = 0
        var i = 0
        while i < len(events):
            var x = events[i].x
            changed.clear()
            while i < len(events) and events[i].x == x:
                var y = events[i].y
                var start = i
                while i < len(events) and events[i].x == x and events[i].y == y:
                    i += 1
                if (i - start) & 1:
                    changed.append(y)
            if len(changed):
                result._append(last, x, active)
                _merge[_Parity](active, changed, work)
                swap(active, work)
                last = x
        self = result^

    @staticmethod
    def from_rectangles(
        rectangles: List[IntRect],
    ) raises OrthogonalError -> Self:
        """Own the union of borrowed rectangles. Ignore zero area.

        Check bounds and orientation even when degenerate. Empty gives
        empty. For n inputs and r output rectangles use O(1+(n+r) log(1+n))
        worst-case work and O(1+n+r) storage. Repeated rectangles count
        only once.
        """
        if len(rectangles) > Int.max // 128:
            raise OrthogonalError.storage_bounds
        var events = List[_Event]()
        var ends = List[Int]()
        for r in rectangles:
            _check(r.left, r.bottom)
            _check(r.right, r.top)
            if r.left > r.right or r.bottom > r.top:
                raise OrthogonalError.reversed_rectangle
            if r.left < r.right and r.bottom < r.top:
                events.append(_Event(r.left, r.bottom, r.top, 1))
                events.append(_Event(r.right, r.bottom, r.top, -1))
                ends.append(r.bottom)
                ends.append(r.top)
        var result = Self()
        if not len(events):
            return result^
        var ys = _unique_coordinates(ends^)
        sort(events, _opens_first)
        var cover = List[Int](length=4 * len(ys), fill=0)
        var lengths = cover.copy()
        var edges = List[Int]()
        var last = events[0].x
        var i = 0
        while i < len(events):
            # A rectangle ending here cannot be the only cover of cells that
            # another one adds here. So removals never undo additions, and
            # the section changes exactly when some update changes its length.
            var x = events[i].x
            var changed = False
            while i < len(events) and events[i].x == x:
                var height = lengths[1]
                _update(ys, cover, lengths, 1, 0, len(ys) - 1, events[i])
                changed = changed or lengths[1] != height
                i += 1
            if changed:
                result._append(last, x, edges)
                edges.clear()
                _collect(ys, lengths, 1, 0, len(ys) - 1, edges)
                last = x
        return result^

    def _append(
        mut self,
        left: Int,
        right: Int,
        edges: ImmSpan[Int, _],
        var height: Int = 0,
    ) raises OrthogonalError:
        if not len(edges):
            return
        if not height:
            for j in range(0, len(edges), 2):
                height += edges[j + 1] - edges[j]
        self._area += (right - left) * height
        var n = len(self._strips)
        if n and self._strips[n - 1].right == left:
            var prev = self._strips[n - 1]
            if prev.stop - prev.start == len(edges):
                var same = True
                for j in range(len(edges)):
                    if self._edges[prev.start + j] != edges[j]:
                        same = False
                        break
                if same:
                    self._strips[n - 1].right = right
                    return
        var start = len(self._edges)
        if (
            n >= Int.max // size_of[_Strip]()
            or len(edges) > Int.max // 16 - start
        ):
            raise OrthogonalError.storage_bounds
        self._edges.extend(edges)
        var covered = 0
        for j in range(0, len(edges), 2):
            self._below.append(covered)
            covered += edges[j + 1] - edges[j]
        self._strips.append(
            _Strip(left, right, start, len(self._edges), height)
        )

    def __eq__(self, other: Self) -> Bool:
        """Compare regions exactly, including two empty sets. O(1+r+s)."""
        if self._area != other._area or len(self._strips) != len(other._strips):
            return False
        for i in range(len(self._strips)):
            var a = self._strips[i]
            var b = other._strips[i]
            if a.left != b.left or a.right != b.right or a.stop != b.stop:
                return False
        return self._edges == other._edges

    def is_empty(self) -> Bool:
        """Return whether there is no occupied cell in O(1)."""
        return not len(self._strips)

    def area(self) -> Int:
        """Return the exact area, zero for empty, in O(1)."""
        return self._area

    def perimeter(self) -> _Length:
        """Exact exterior and hole boundary length. O(1+r), zero for empty."""
        var length = _Length(0)
        for i in range(len(self._strips)):
            var s = self._strips[i]
            var height = s.height
            if i and self._strips[i - 1].right == s.left:
                var p = self._strips[i - 1]
                height -= _common(
                    self._edges[p.start : p.stop], self._edges[s.start : s.stop]
                )
            length += _Length(height) * 2 + _Length(s.right - s.left) * _Length(
                s.stop - s.start
            )
        return length

    def rectangles(self) -> List[IntRect]:
        """Own disjoint vertical tiles, ordered by left then bottom.

        Return an empty list for empty. O(1+r) work and output storage.
        """
        var output = List[IntRect](capacity=len(self._edges) // 2)
        for s in self._strips:
            for j in range(s.start, s.stop, 2):
                output.append(
                    IntRect(s.left, self._edges[j], s.right, self._edges[j + 1])
                )
        return output^

    def _find(self, x: Int) -> Int:
        var index = upper_bound(ImmSpan(self._strips), x, key=lambda s: s.right)
        if index == len(self._strips) or x < self._strips[index].left:
            return -1
        return index

    def contains_cell(self, x: Int, y: Int) -> Bool:
        """Is the open unit cell above and right of (x,y) filled?

        Accept all Int coordinates. Empty gives false. O(log(2+r)).
        """
        var index = self._find(x)
        if index < 0:
            return False
        var s = self._strips[index]
        return Bool(upper_bound(self._edges[s.start : s.stop], y) & 1)

    def section(self, x: Int) -> IntervalSet[Int]:
        """Own the y coverage just to the right of x, empty outside.

        Accept all Int coordinates. O(log(2+r)+k) work and O(1+k)
        space for k returned half-open ranges.
        """
        var ranges = List[IntervalRange[Int]]()
        var index = self._find(x)
        if index >= 0:
            var s = self._strips[index]
            for j in range(s.start, s.stop, 2):
                ranges.append(IntervalRange(self._edges[j], self._edges[j + 1]))
        return IntervalSet[Int]._from_ascending(ranges)

    def locate(self, point: IntPoint) -> PointLocation:
        """Classify any lattice point in O(log(2+r)). Empty gives outside."""
        var x = point.x
        var y = point.y
        if x < -_Limit or x > _Limit or y < -_Limit or y > _Limit:
            return .outside
        var a = self.contains_cell(x, y)
        var b = self.contains_cell(x - 1, y)
        var c = self.contains_cell(x, y - 1)
        var d = self.contains_cell(x - 1, y - 1)
        if a and b and c and d:
            return .inside
        if a or b or c or d:
            return .boundary
        return .outside

    def _left(self, i: Int) -> Int:
        return self._strips[i].left if i < len(self._strips) else Int.max

    def _current(self, i: Int, x: Int) -> _Strip:
        var start = self._left(i)
        if x < start:
            return _Strip(x, start, 0, 0, 0)
        return self._strips[i]

    def _combine[
        R: _Rule
    ](
        mut self,
        x: Int,
        end: Int,
        a: ImmSpan[Int, _],
        ah: Int,
        b: ImmSpan[Int, _],
        bh: Int,
        mut work: List[Int],
    ) raises OrthogonalError:
        # A gap contributes no toggles. A covering interval leaves
        # only two possible states inside the covering section.
        comptime left = R.inside(True, False)
        comptime right = R.inside(False, True)
        comptime both = R.inside(True, True)
        if not bh:
            comptime if left:
                self._append(x, end, a, ah)
            return
        if not ah:
            comptime if right:
                self._append(x, end, b, bh)
            return
        comptime if both or not left:
            if _covers(a, b):
                comptime if both:
                    comptime if left:
                        self._append(x, end, a, ah)
                    else:
                        self._append(x, end, b, bh)
                return
        comptime if both or not right:
            if _covers(b, a):
                comptime if both:
                    comptime if right:
                        self._append(x, end, b, bh)
                    else:
                        self._append(x, end, a, ah)
                return
        _merge[R](a, b, work)
        self._append(x, end, work)

    def _overlay[R: _Rule](self, other: Self) raises OrthogonalError -> Self:
        var result = Self()
        var work = List[Int]()
        var i = 0
        var j = 0
        var x = min(self._left(i), other._left(j))
        while x != Int.max:
            var a = self._current(i, x)
            var b = other._current(j, x)
            var end = min(a.right, b.right)
            if end == Int.max:
                break
            result._combine[R](
                x,
                end,
                self._edges[a.start : a.stop],
                a.height,
                other._edges[b.start : b.stop],
                b.height,
                work,
            )
            i += Int(a.right == end and a.stop > 0)
            j += Int(b.right == end and b.stop > 0)
            x = end
        return result^

    def union(self, other: Self) raises OrthogonalError -> Self:
        """Own coverage in either set. Inputs may alias. Empty is identity.

        Take O(1+v) work for v input endpoints visited across all
        shared x slabs, at worst O((1+r)(1+s)) for r and s tiles.
        Use O(1+r+s) scratch and space linear in the output.
        """
        return self._overlay[_Join](other)

    def intersection(self, other: Self) raises OrthogonalError -> Self:
        """Own the positive-area intersection. An empty operand gives empty.

        Borrow both sets, allowing aliases. Same slab visits, complexity
        and storage checks as union. Shared sides alone contribute nothing.
        """
        if self.is_empty() or other.is_empty():
            return Self()
        return self._overlay[_Both](other)

    def _overlap[first: Bool](self, other: Self) -> Int:
        # One of the two strips ends at each step. Work near the smaller
        # section can be charged to that strip, hence once to each tile.
        var area = 0
        var i = 0
        var j = 0
        while i < len(self._strips) and j < len(other._strips):
            var a = self._strips[i]
            var b = other._strips[j]
            var left = max(a.left, b.left)
            var right = min(a.right, b.right)
            if left < right:
                var u = _Section(
                    self._edges[a.start : a.stop],
                    self._below[a.start // 2 : a.stop // 2],
                    a.height,
                )
                var v = _Section(
                    other._edges[b.start : b.stop],
                    other._below[b.start // 2 : b.stop // 2],
                    b.height,
                )
                var height: Int
                if len(u.edges) > _Search * len(v.edges):
                    height = u.common[first](v.edges)
                elif len(v.edges) > _Search * len(u.edges):
                    height = v.common[first](u.edges)
                else:
                    height = _common[first](u.edges, v.edges)
                comptime if first:
                    if height:
                        return 1
                else:
                    area += (right - left) * height
            # A strip ending at this boundary cannot meet a later
            # strip of the other set. An equal end consumes both.
            i += Int(a.right == right)
            j += Int(b.right == right)
        return area

    def intersects(self, other: Self) -> Bool:
        """Stop on the first shared cell. Empty or boundary-only gives false.

        Read-only, no allocation. O(1+(r+s) log(2+r+s)) worst-case work
        for r and s tiles, O(1) scratch.
        """
        return Bool(self._overlap[True](other))

    def intersection_area(self, other: Self) -> Int:
        """Return exact area without constructing tiles. Zero for empty.

        Read-only. O(1+(r+s) log(2+r+s)) worst-case work, O(1) scratch.
        """
        return self._overlap[False](other)

    def difference(self, other: Self) raises OrthogonalError -> Self:
        """Own cells in self but absent from other. Inputs may alias.

        Subtracting empty gives an independent copy. Empty minus
        anything gives empty. Same bounds and storage checks as union.
        """
        if self.is_empty() or other.is_empty():
            return self.copy()
        return self._overlay[_Subtract](other)

    def difference_area(self, other: Self) -> Int:
        """Exact remaining area, zero for an empty left operand.

        Read-only. O(1+(r+s) log(2+r+s)) worst-case work, O(1) scratch.
        """
        return self._area - self.intersection_area(other)

    def is_subset(self, other: Self) -> Bool:
        """Is every occupied cell also in other? Empty is always a subset.

        Read-only. O(1+(r+s) log(2+r+s)) worst-case work, O(1) scratch.
        """
        if self._area >= other._area:
            return self == other
        return self.difference_area(other) == 0

    def symmetric_difference(self, other: Self) raises OrthogonalError -> Self:
        """Own cells in exactly one set. Empty is identity, aliases cancel.

        No mutation. Same slab visits, bounds and storage checks as union.
        """
        return self._overlay[_Parity](other)

    def symmetric_difference_area(self, other: Self) -> Int:
        """Measure the cells where coverage differs. Two empty sets give zero.

        No allocation or mutation. O(1+(r+s) log(2+r+s)) worst-case work
        and O(1) scratch. Both the sum and twice the overlap fit in Int.
        """
        return self._area + other._area - 2 * self.intersection_area(other)
