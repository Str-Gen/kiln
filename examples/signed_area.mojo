from datastructures import IntPoint, doubled_signed_area


def main() raises:
    comptime P = IntPoint
    var triangle: List[P] = [P(0, 0), P(5, 0), P(0, 3)]
    print(doubled_signed_area(triangle))  # 15 represents 7.5
    triangle.reverse()
    print(doubled_signed_area(triangle))
