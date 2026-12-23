from datastructures import IntPoint, point_in_polygon


def main() raises:
    var zone: List[List[IntPoint]] = [
        [IntPoint(0, 0), IntPoint(8, 0), IntPoint(0, 8)]
    ]
    print(
        point_in_polygon(IntPoint(1, 1), zone),
        point_in_polygon(IntPoint(4, 4), zone),
    )
