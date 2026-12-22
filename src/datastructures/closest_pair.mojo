"""Exact planar closest pair. See docs/blue1/closest_pair.md."""

from std.sys import size_of
from .convex_hull import IntPoint


@fieldwise_init
struct PointPair(ImplicitlyCopyable):
    """Two original input indices in increasing order and their squared distance.
    """

    var first: Int
    var second: Int
    var squared_distance: Int


@fieldwise_init
struct _Site(ImplicitlyCopyable):
    var x: Int
    var y: Int
    var id: Int


def _earlier(a: _Site, b: _Site) -> Bool:
    if a.x != b.x:
        return a.x < b.x
    return a.y < b.y or (a.y == b.y and a.id < b.id)


def _sites(points: List[IntPoint]) raises -> List[_Site]:
    if len(points) > Int.max // size_of[_Site]() // 2:
        raise Error("oversized planar point set")
    var sites = List[_Site](capacity=len(points))
    for i in range(len(points)):
        points[i]._check()
        sites.append(_Site(points[i].x, points[i].y, i))
    sort[stable=True](sites, _earlier)
    return sites^


def _pair(a: _Site, b: _Site) -> PointPair:
    var dx = a.x - b.x
    var dy = a.y - b.y
    return PointPair(min(a.id, b.id), max(a.id, b.id), dx * dx + dy * dy)


def _choose[far: Bool](a: PointPair, b: PointPair) -> PointPair:
    if a.squared_distance != b.squared_distance:
        return a if (a.squared_distance > b.squared_distance) == far else b
    if a.first != b.first:
        return a if a.first < b.first else b
    return a if a.second < b.second else b


@inline(.never)
def _divide(
    mut a: List[_Site], mut work: List[_Site], lo: Int, hi: Int
) -> PointPair:
    if hi - lo < 2:
        return PointPair(-1, -1, Int.max)
    var mid = lo + (hi - lo) // 2
    var split = a[mid].x
    var left = _divide(a, work, lo, mid)
    var right = _divide(a, work, mid, hi)
    var best = _choose[False](left, right)
    var i = lo
    var j = mid
    for k in range(lo, hi):
        if j == hi or (i < mid and a[i].y <= a[j].y):
            work[k] = a[i]
            i += 1
        else:
            work[k] = a[j]
            j += 1
    for k in range(lo, hi):
        a[k] = work[k]
    # Reuse the merge space for the strip, already in y order.
    var size = lo
    for k in range(lo, hi):
        var dx = a[k].x - split
        if dx * dx > best.squared_distance:
            continue
        var prev = size
        while prev > lo:
            prev -= 1
            var dy = a[k].y - work[prev].y
            if dy * dy > best.squared_distance:
                break
            best = _choose[False](best, _pair(a[k], work[prev]))
        work[size] = a[k]
        size += 1
    return best


def closest_pair(points: List[IntPoint]) raises -> Optional[PointPair]:
    """Minimize squared distance then the ascending input-ID pair.

    Borrow points with coordinates in ±10⁹. Validate even singletons.
    Reject out-of-range points or oversized storage. None below two
    points. O(1+n log(n+1)) time and O(1+n) peak extra space.
    """
    var a = _sites(points)
    var n = len(a)
    if n < 2:
        return None
    var same = PointPair(-1, -1, Int.max)
    for i in range(1, n):
        if a[i - 1].x == a[i].x and a[i - 1].y == a[i].y:
            same = _choose[False](same, _pair(a[i - 1], a[i]))
    if same.squared_distance == 0:
        return same
    var work = a.copy()
    return _divide(a, work, 0, n)
