"""A point near the great circle but outside a short eastbound route."""
from datastructures import SphericalPoint, GreatCircleArc


def main() raises:
    var route = GreatCircleArc(SphericalPoint(0, 0), SphericalPoint(20, 0))
    var p = SphericalPoint(30, 3)
    print("left of great circle, km", route.cross_track(p, 6371))
    print("distance to route, km", route.distance_to(p, 6371))
    var (q, t) = route.closest(p)
    print("closest", q.longitude(), q.latitude(), "fraction", t)
