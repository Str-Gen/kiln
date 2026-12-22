from datastructures import SpatialHash, IntPoint


def main() raises:
    var g = SpatialHash([IntPoint(-2, 0), IntPoint(4, 0)], 2)
    g.move_point(1, IntPoint(0, 0))
    var r = g.within(IntPoint(-1, 0), 1)
    sort(r.ids)
    print(r.ids)
