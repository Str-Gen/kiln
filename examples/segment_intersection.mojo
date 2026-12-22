from datastructures import IntPoint, segment_intersection


def main() raises:
    var hit = segment_intersection(
        IntPoint(0, 0), IntPoint(3, 3), IntPoint(0, 3), IntPoint(3, 0)
    )
    print(hit.count, Int(hit.x), hit.denominator)
    print(
        segment_intersection(
            IntPoint(0, 0), IntPoint(0, 0), IntPoint(0, 0), IntPoint(2, 1)
        ).count
    )
