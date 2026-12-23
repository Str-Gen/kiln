"""Planar diameter by rotating calipers. See docs/blue1/farthest_pair.md."""

from .convex_hull import IntPoint, convex_hull, _turn
from .closest_pair import PointPair, _Site, _sites, _choose, _pair


def _original(sites: List[_Site], p: IntPoint) -> _Site:
    var lo = 0
    var hi = len(sites)
    while lo < hi:
        var mid = lo + (hi - lo) // 2
        var a = sites[mid]
        if a.x < p.x or (a.x == p.x and a.y < p.y):
            lo = mid + 1
        else:
            hi = mid
    return sites[lo]


def farthest_pair(points: List[IntPoint]) raises -> Optional[PointPair]:
    """Maximize squared distance, then minimize the ascending input-ID pair.

    Borrow points with coordinates in ±10⁹. Validate even singletons.
    Reject out-of-range points or oversized storage. None below two
    points. O(1+n log(n+1)) time and O(1+n) extra space.
    """
    var sites = _sites(points)
    if len(points) < 2:
        return None
    var compact = List[IntPoint](capacity=len(points))
    compact.extend(Span(points))
    var hull = convex_hull(compact)
    var n = len(hull)
    if n == 1:
        return PointPair(0, 1, 0)
    var ids = List[_Site](capacity=n)
    for p in hull:
        ids.append(_original(sites, p))
    var best = _pair(ids[0], ids[1])
    if n == 2:
        return best
    var j = 1
    for i in range(n):
        var next = (i + 1) % n
        var area = _turn(hull[i], hull[next], hull[j])
        var k = (j + 1) % n
        while _turn(hull[i], hull[next], hull[k]) > area:
            j = k
            area = _turn(hull[i], hull[next], hull[j])
            k = (j + 1) % n
        best = _choose[True](best, _pair(ids[i], ids[j]))
        best = _choose[True](best, _pair(ids[next], ids[j]))
        # A parallel supporting edge makes both endpoints antipodal.
        if _turn(hull[i], hull[next], hull[k]) == area:
            best = _choose[True](best, _pair(ids[i], ids[k]))
            best = _choose[True](best, _pair(ids[next], ids[k]))
    return best
