"""Exact ring simplicity with witnesses. See docs/blue1/ring_simplicity.md."""

from std.collections import ImmSpan

from .any_segments_intersect import LineSegment, _sweep
from .convex_hull import IntPoint
from .segment_intersection import segment_intersection


def _same_vertex(a: IntPoint, b: IntPoint) -> Bool:
    return a.x == b.x and a.y == b.y


def _ring_size(ring: List[IntPoint]) raises -> Int:
    for p in ring:
        p._check()
    var n = len(ring)
    if n > 1 and _same_vertex(ring[0], ring[n - 1]):
        return n - 1
    return n


@fieldwise_init
struct RingSimplicity(ImplicitlyCopyable):
    """Owned result, O(1) copy. Indices name conflicting edge starts.

    Both are −1 for simple or short rings. A zero-length edge names
    itself twice. Otherwise the two indices are in increasing order.
    """

    var simple: Bool
    var first_edge: Int
    var second_edge: Int


# Up to this many edges, testing all pairs beats sorting and balancing.
comptime _PAIRWISE = 32


def _conflict(ring: ImmSpan[IntPoint, _], i: Int, j: Int) raises -> Bool:
    # A distinct pair of nonzero edges. Neighbors share exactly their joint.
    var n = len(ring)
    var gap = abs(i - j)
    var hit = segment_intersection(
        ring[i],
        ring[i + 1 if i + 1 < n else 0],
        ring[j],
        ring[j + 1 if j + 1 < n else 0],
    )
    return hit.count != Int(gap == 1 or gap == n - 1)


def _sweep_conflict(ring: ImmSpan[IntPoint, _]) raises -> Bool:
    # At least three distinct edges, without closure or zero lengths. At
    # any point at most two edges end or start as neighbors in the ring.
    # Each other edge through it conflicts with both.
    var n = len(ring)
    var edges = List[LineSegment](capacity=n)
    for i in range(n):
        edges.append(
            LineSegment(ring[i].copy(), ring[i + 1 if i + 1 < n else 0].copy())
        )

    def conflict(i: Int, j: Int) raises {imm ring} -> Bool:
        return _conflict(ring, i, j)

    return _sweep(edges, conflict)


def _is_simple(ring: List[IntPoint]) raises -> Bool:
    # The decision of ring_simplicity without its search for a witness.
    var n = _ring_size(ring)
    if n < 3:
        return False
    for i in range(n):
        if _same_vertex(ring[i], ring[i + 1 if i + 1 < n else 0]):
            return False
    return not _sweep_conflict(Span(ring)[:n])


@fieldwise_init
struct _Box(ImplicitlyCopyable):
    var left: Int
    var bottom: Int
    var right: Int
    var top: Int

    @staticmethod
    def around(a: IntPoint, b: IntPoint) -> Self:
        return Self(min(a.x, b.x), min(a.y, b.y), max(a.x, b.x), max(a.y, b.y))

    def meets(self, other: Self) -> Bool:
        return (
            self.left <= other.right
            and other.left <= self.right
            and self.bottom <= other.top
            and other.bottom <= self.top
        )

    def join(self, other: Self) -> Self:
        return Self(
            min(self.left, other.left),
            min(self.bottom, other.bottom),
            max(self.right, other.right),
            max(self.top, other.top),
        )


def _first_conflict(ring: ImmSpan[IntPoint, _]) raises -> RingSimplicity:
    # Boxes over runs of consecutive edges, in heap order with a power of
    # two leaves. Each edge scans later leaves from left to right, so the
    # first hit is the lexicographically first pair.
    var n = len(ring)
    var leaves = 1
    while leaves < n:
        leaves *= 2
    comptime empty = _Box(Int.max, Int.max, Int.min, Int.min)
    var boxes = List[_Box](length=2 * leaves, fill=empty)
    for i in range(n):
        boxes[leaves + i] = _Box.around(
            ring[i], ring[i + 1 if i + 1 < n else 0]
        )
    for node in range(leaves - 1, 0, -1):
        boxes[node] = boxes[2 * node].join(boxes[2 * node + 1])
    for i in range(n - 1):
        var box = boxes[leaves + i]
        var node = leaves + i + 1
        while True:
            if boxes[node].meets(box):
                if node < leaves:
                    node *= 2
                    continue
                if _conflict(ring, i, node - leaves):
                    return RingSimplicity(False, i, node - leaves)
            while node & 1:
                node >>= 1
            if node == 0:
                break
            node += 1
    return RingSimplicity(True, -1, -1)


def ring_simplicity(ring: List[IntPoint]) raises -> RingSimplicity:
    """Check a borrowed ring for conflicting edges, exactly.

    Ignore one optional closure. Fewer than three vertices fail. Reject
    coordinates beyond ±10⁹. Adjacent edges may share only their joint.
    Accept or reject in O(1+n log(n+1)) worst-case time and O(1+n) space.
    Naming the first pair of a rejected ring takes O(n²) further time in
    the worst case, less when boxes separate most of its edges.
    """
    var n = _ring_size(ring)
    if n < 3:
        return RingSimplicity(False, -1, -1)
    var open = Span(ring)[:n]
    for i in range(n):
        if _same_vertex(open[i], open[i + 1 if i + 1 < n else 0]):
            return RingSimplicity(False, i, i)
    if n > _PAIRWISE:
        if not _sweep_conflict(open):
            return RingSimplicity(True, -1, -1)
        return _first_conflict(open)
    for i in range(n):
        for j in range(i + 1, n):
            if _conflict(open, i, j):
                return RingSimplicity(False, i, j)
    return RingSimplicity(True, -1, -1)
