from datastructures import IntPoint, convex_hull


def main() raises:
    var fence = convex_hull(
        [IntPoint(0, 0), IntPoint(0, 4), IntPoint(3, 0), IntPoint(1, 1)]
    )
    print(len(fence), len(convex_hull([])))
