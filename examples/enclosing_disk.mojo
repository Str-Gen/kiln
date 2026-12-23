from datastructures import IntPoint, enclosing_disk


def main() raises:
    var points: List[IntPoint] = [
        IntPoint(-2, 0),
        IntPoint(2, 0),
        IntPoint(0, 3),
    ]
    var r = enclosing_disk(points)
    if r:
        ref d = r.value()
        print(d.center_x, d.center_y, d.radius, d.support)
