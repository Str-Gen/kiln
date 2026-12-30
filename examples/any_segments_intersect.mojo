"""Check whether any planned cable routes touch."""
from datastructures import IntPoint, LineSegment, any_segments_intersect


def main() raises:
    comptime P = IntPoint
    var routes: List[LineSegment] = [
        LineSegment(P(0, 0), P(6, 2)),
        LineSegment(P(0, 3), P(6, 4)),
        LineSegment(P(2, 5), P(5, 9)),
    ]
    print("touching", any_segments_intersect(routes))
    routes.append(LineSegment(P(4, 0), P(4, 4)))
    print("touching", any_segments_intersect(routes))
