from datastructures import IntPoint, farthest_pair


def main() raises:
    var points: List[IntPoint] = [
        IntPoint(2, 2),
        IntPoint(0, 0),
        IntPoint(2, 0),
        IntPoint(5, 1),
    ]
    var r = farthest_pair(points)
    if r:
        print(r.value().first, r.value().second, r.value().squared_distance)
