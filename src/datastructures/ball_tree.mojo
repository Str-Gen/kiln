"""Static scalar Euclidean queries with outward-rounded binary64 distances.

Compile consumers with --fp-mode contract=off. See docs/ball-tree.md for the
numeric contract: exact query results refer to the specified upper distance,
not a correctly rounded real norm. Radius boundaries use that upper distance.
"""
from std.collections import Array, ImmSpan, Span
from std.math import sqrt
from std.memory import bitcast
from .priority_queue import PriorityQueue
from .selection import nth_element

comptime _INF = bitcast[DType.float64](UInt64(0x7FF0000000000000))
comptime _MAX_FINITE = bitcast[DType.float64](UInt64(0x7FEFFFFFFFFFFFFF))


def _up(x: Float64) -> Float64:
    if x == _INF:
        return x
    return bitcast[DType.float64](bitcast[DType.uint64](x) + UInt64(1))


def _down(x: Float64) -> Float64:
    if x <= 0:
        return 0
    return bitcast[DType.float64](bitcast[DType.uint64](x) - UInt64(1))


@fieldwise_init
struct Point[D: Int](Copyable, Movable):
    """D coordinates, inline and independently owned; D must be positive.

    Point construction stores coordinates as supplied. BallTree construction,
    queries, and distance() reject nonfinite coordinates through validate().
    """

    var coords: Array[Float64, Self.D]

    def validate(self) raises:
        """Check D>0 at compile time and finite coordinates in O(D) time.

        Raises Error for NaN/infinity. Borrows self; O(1) scratch storage.
        """
        comptime assert Self.D > 0, "dimension must be positive"
        for j in range(Self.D):
            if not abs(self.coords[j]) <= _MAX_FINITE:
                raise Error("coordinates must be finite")


def _distance[D: Int, upper: Bool = True](a: Point[D], b: Point[D]) -> Float64:
    """Outward Euclidean bound in O(D) time and O(D) scratch storage.

    Preconditions: D > 0, finite coordinates, IEEE round-to-nearest with
    gradual underflow, contraction disabled. Does not validate inputs; tree
    APIs do. Equal points return zero; overflow may return positive infinity.
    upper=True defines result distances and closed-radius membership.
    """
    var deltas = Array[Float64, D](fill=0)
    var scale = Float64(0)
    for j in range(D):
        var x = abs(a.coords[j] - b.coords[j])
        # Equal coordinates must have exactly zero distance, including -0.
        if a.coords[j] != b.coords[j]:
            comptime if upper:
                x = _up(x)
            else:
                x = _down(x)
        deltas[j] = x
        scale = max(scale, x)
    if scale == 0 or scale == _INF:
        return scale
    var total = Float64(0)
    for j in range(D):
        if deltas[j] == 0:
            continue
        var ratio = deltas[j] / scale
        comptime if upper:
            ratio = _up(ratio)
            total = _up(total + _up(ratio * ratio))
        else:
            ratio = _down(ratio)
            total = _down(total + _down(ratio * ratio))
    comptime if upper:
        return _up(scale * _up(sqrt(total)))
    else:
        return _down(scale * _down(sqrt(total)))


@fieldwise_init
struct Hit(ImplicitlyCopyable, Movable):
    """Owned original input ID and outward-rounded Euclidean distance.

    Distance can be positive infinity for finite inputs; see docs/ball-tree.md.
    """

    var id: Int
    var distance: Float64


def _before(a: Hit, b: Hit) -> Bool:
    return a.distance < b.distance or (a.distance == b.distance and a.id < b.id)


def _after(a: Hit, b: Hit) -> Bool:
    return _before(b, a)


@fieldwise_init
struct _Node[D: Int](Copyable, Movable):
    var center: Point[Self.D]
    var radius: Float64
    var begin: Int
    var end: Int
    var left: Int
    var right: Int


def _build[
    D: Int, leaf_capacity: Int
](
    points: ImmSpan[Point[D], _],
    mut ids: List[Int],
    mut nodes: List[_Node[D]],
    lo: Int,
    hi: Int,
    depth: Int,
) raises -> Int:
    var mid = lo + (hi - lo) // 2
    if hi - lo > leaf_capacity:
        var axis = depth % D

        def less(a: Int, b: Int) {imm points, imm axis} -> Bool:
            var x = points[a].coords[axis]
            var y = points[b].coords[axis]
            return x < y or (x == y and a < b)

        nth_element(MutSpan(ids)[lo:hi], mid - lo, less)
    # An actual descendant is an overflow-free deterministic center. The
    # median along the split axis keeps the enclosing radius small.
    var center = points[ids[mid]].copy()
    var radius = Float64(0)
    for i in range(lo, hi):
        radius = max(radius, _distance(center, points[ids[i]]))
    var node = len(nodes)
    nodes.append(_Node[D](center^, radius, lo, hi, -1, -1))
    if hi - lo > leaf_capacity:
        var left = _build[D, leaf_capacity](
            points, ids, nodes, lo, mid, depth + 1
        )
        var right = _build[D, leaf_capacity](
            points, ids, nodes, mid, hi, depth + 1
        )
        nodes[node].left = left
        nodes[node].right = right
    return node


struct BallTree[D: Int, leaf_capacity: Int = 16](Copyable, Movable, Sized):
    """Owning static snapshot with deterministic distance/ID query ordering.

    Fields and methods prefixed with an underscore are implementation details;
    mutating them is unsupported. See docs/ball-tree.md for numeric semantics.
    """

    var _points: List[Point[Self.D]]
    var _ids: List[Int]
    var _nodes: List[_Node[Self.D]]

    def __init__(out self, points: List[Point[Self.D]]) raises:
        """Borrow List input with the same contract as the span overload."""
        self = Self(Span(points))

    def __init__(out self, points: ImmSpan[Point[Self.D], _]) raises:
        """Copy finite input into a static snapshot; accept empty and duplicates.

        D and leaf_capacity must be positive at compile time. Nonfinite input
        raises Error. Input is borrowed and unchanged. Input IDs are its indices.
        Worst-case O(nD log(n+1)) build, O(nD) owned storage.
        Copies are independent, O(nD); moves transfer storage in O(1).
        """
        comptime assert Self.D > 0, "dimension must be positive"
        comptime assert Self.leaf_capacity > 0, "leaf capacity must be positive"
        self._points = List[Point[Self.D]](capacity=len(points))
        self._ids = List[Int]()
        self._nodes = List[_Node[Self.D]]()
        for i in range(len(points)):
            points[i].validate()
            self._points.append(points[i].copy())
            self._ids.append(i)
        if len(points) > 0:
            _ = _build[Self.D, Self.leaf_capacity](
                points, self._ids, self._nodes, 0, len(points), 0
            )
        var packed = List[Point[Self.D]](capacity=len(points))
        for i in range(len(points)):
            packed.append(self._points[self._ids[i]].copy())
        self._points = packed^

    def __len__(self) -> Int:
        """O(1); number of records including duplicates."""
        return len(self._points)

    def _lower(self, index: Int, query: Point[Self.D]) -> Float64:
        if self._nodes[index].radius == _INF:
            return 0
        var lower = _distance[Self.D, False](query, self._nodes[index].center)
        return _down(max(Float64(0), lower - self._nodes[index].radius))

    def _nearest(
        self,
        index: Int,
        query: Point[Self.D],
        limit: Int,
        mut best: PriorityQueue[Hit, _after],
    ) raises:
        """Keep the limit least hits, with the greatest of them on top."""
        # Strict comparison preserves all possible equal-distance, lower-ID ties.
        if (
            len(best) == limit
            and self._lower(index, query) > best.peek_ref().distance
        ):
            return
        if self._nodes[index].left < 0:
            for i in range(self._nodes[index].begin, self._nodes[index].end):
                var hit = Hit(self._ids[i], _distance(query, self._points[i]))
                if len(best) == limit:
                    if not _before(hit, best.peek_ref()):
                        continue
                    _ = best.pop()
                best.push(hit)
            return
        var left = self._nodes[index].left
        var right = self._nodes[index].right
        if self._lower(right, query) < self._lower(left, query):
            swap(left, right)
        self._nearest(left, query, limit, best)
        self._nearest(right, query, limit, best)

    def _collect(
        self,
        index: Int,
        query: Point[Self.D],
        radius: Float64,
        mut hits: List[Hit],
    ):
        """Append every hit within the radius in tree order."""
        if self._lower(index, query) > radius:
            return
        if self._nodes[index].left < 0:
            for i in range(self._nodes[index].begin, self._nodes[index].end):
                var d = _distance(query, self._points[i])
                if d <= radius:
                    hits.append(Hit(self._ids[i], d))
            return
        self._collect(self._nodes[index].left, query, radius, hits)
        self._collect(self._nodes[index].right, query, radius, hits)

    def knn(self, query: Point[Self.D], k: Int) raises -> List[Hit]:
        """Owned sorted min(k,n) hits; negative k/nonfinite query raises; k=0 empty.

        No mutation or invalidation. For k>0, O((n+1)D + n log(min(k,n)+1))
        worst-case time and O(D + min(k,n) + log(n+1)) auxiliary storage,
        including output. k=0 takes O(D) validation and O(1) storage.
        """
        query.validate()
        if k < 0:
            raise Error("k must be nonnegative")
        var limit = min(k, len(self))
        var best = PriorityQueue[Hit, _after]()
        if limit > 0:
            self._nearest(0, query, limit, best)
        var hits = List[Hit](capacity=limit)
        while len(best):
            hits.append(best.pop())
        hits.reverse()
        return hits^

    def nearest(self, query: Point[Self.D]) raises -> Hit:
        """Owned nearest hit; empty/nonfinite query raises.

        O((n+1)D) worst-case time, O(D + log(n+1)) auxiliary storage.
        No mutation or invalidation.
        """
        query.validate()
        if len(self) == 0:
            raise Error("nearest requires a nonempty tree")
        var hits = self.knn(query, 1)
        return hits[0]

    def within_radius(
        self, query: Point[Self.D], radius: Float64
    ) raises -> List[Hit]:
        """Owned sorted hits with distance <= radius; invalid radius/query raises.

        Radius must be finite and nonnegative. O((n+1)D + m log(m+1)) worst-case
        time for m hits, O(D + m + log(n+1)) auxiliary storage including output.
        No mutation or invalidation.
        """
        query.validate()
        if not radius >= 0 or not radius <= _MAX_FINITE:
            raise Error("radius must be finite and nonnegative")
        var hits = List[Hit]()
        if len(self) > 0:
            self._collect(0, query, radius, hits)
            sort(hits, _before)
        return hits^


def distance[D: Int](a: Point[D], b: Point[D]) raises -> Float64:
    """Return the specified upper Euclidean distance for finite points.

    D must be positive at compile time. NaN/infinite coordinates raise Error.
    Equal points return zero; overflow may return positive infinity. Requires
    IEEE round-to-nearest, gradual underflow, and --fp-mode contract=off.
    O(D) time and scratch storage. Borrows inputs; no mutation/invalidation.
    """
    a.validate()
    b.validate()
    return _distance(a, b)
