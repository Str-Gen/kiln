"""Shamos-Hoey crossing detection. See docs/blue1/segment_intersection.md."""

from std.collections import ImmSpan, MutSpan
from .convex_hull import IntPoint, _before, _turn
from .intrusive_avl import AVLNode, IntrusiveAVL
from .segment_intersection import segment_intersection


@fieldwise_init
struct LineSegment(Copyable, Movable):
    """Own both ends of a closed segment. Equal ends name a point."""

    var start: IntPoint
    var end: IntPoint


@fieldwise_init
struct _Active(Comparable, Movable):
    # Ends in lexicographic order. The sweep line moves the same way, so it
    # meets a vertical segment from the bottom up.
    var low: IntPoint
    var high: IntPoint

    def __eq__(self, other: Self) -> Bool:
        return not self < other and not other < self

    def __lt__(self, other: Self) -> Bool:
        # Whether self lies below other where the later one starts. Ties at
        # that point go by the direction in which the later one leaves.
        if _before(other.low, self.low):
            var side = _turn(other.low, other.high, self.low)
            if side == 0:
                side = _turn(other.low, other.high, self.high)
            return side < 0
        var side = _turn(self.low, self.high, other.low)
        if side == 0:
            side = _turn(self.low, self.high, other.high)
        return side > 0


@fieldwise_init
struct _Stop(ImplicitlyCopyable):
    var x: Int
    var y: Int
    var closes: Bool
    var segment: Int

    def __lt__(self, other: Self) -> Bool:
        if self.x != other.x:
            return self.x < other.x
        if self.y != other.y:
            return self.y < other.y
        # Closed segments: open everything at a point before closing there.
        if self.closes != other.closes:
            return other.closes
        return self.segment < other.segment


def _earlier(a: _Stop, b: _Stop) -> Bool:
    return a < b


def _sweep(
    segments: ImmSpan[LineSegment, _],
    conflict: Some[def(Int, Int) raises -> Bool],
) raises -> Bool:
    # Coordinates are already checked. conflict(i, j) decides a pair exactly
    # and may exempt some that share only an end, as long as no three
    # segments through one point are pairwise exempt in their vertical
    # order. Before the first conflicting point the order is that of the
    # plane. The segments through that point are consecutive in it, so two
    # neighbors conflict, and every pair is tested on becoming neighbors.
    var records = List[AVLNode[_Active, Int]](capacity=len(segments))
    var stops = List[_Stop](capacity=2 * len(segments))
    for i in range(len(segments)):
        ref s = segments[i]
        var forward = not _before(s.end, s.start)
        var low = s.start.copy() if forward else s.end.copy()
        var high = s.end.copy() if forward else s.start.copy()
        stops.append(_Stop(low.x, low.y, False, i))
        stops.append(_Stop(high.x, high.y, True, i))
        records.append(AVLNode(_Active(low^, high^), i))
    sort(stops, _earlier)
    var status = IntrusiveAVL(MutSpan(records))
    for stop in stops:
        var i = stop.segment
        if not stop.closes:
            status.insert(i)
        var below = status.before(i)
        var above = status.after(i)
        if stop.closes:
            _ = status.unlink(i)
            if below and above and conflict(below.value(), above.value()):
                return True
        else:
            if below and conflict(below.value(), i):
                return True
            if above and conflict(i, above.value()):
                return True
    return False


def any_segments_intersect(segments: ImmSpan[LineSegment, _]) raises -> Bool:
    """Test whether any two of the borrowed closed segments share a point.

    Touching ends, overlaps and equal points all count. Empty input and one
    segment give False. Reject coordinates outside ±10⁹. All predicates are
    exact. O(1+n log(n+1)) worst-case time and O(1+n) space.
    """
    for s in segments:
        s.start._check()
        s.end._check()

    def meet(i: Int, j: Int) raises {imm segments} -> Bool:
        ref a = segments[i]
        ref b = segments[j]
        return segment_intersection(a.start, a.end, b.start, b.end).count > 0

    return _sweep(segments, meet)
