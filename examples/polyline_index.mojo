from datastructures import IntPoint, PolylineIndex


def main() raises:
    comptime P = IntPoint
    var path = PolylineIndex([P(0, 0), P(3, 4), P(3, 4), P(3, 7)])
    print("length", path.total_length())
    for s in [0.0, 2.5, 5.0, 6.0, 8.0]:
        var p = path.point_at(s)
        print(s, p.coords[0], p.coords[1])
