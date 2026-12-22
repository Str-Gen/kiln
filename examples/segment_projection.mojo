from datastructures import IntPoint, project_to_segment


def main() raises:
    comptime P = IntPoint
    var r = project_to_segment(P(1, 1), P(0, 0), P(2, 1))
    print("closest", r.point.x, r.point.y, "over", r.point.denominator)
    print(
        "squared distance", r.squared_numerator, "over", r.squared_denominator
    )
