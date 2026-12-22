from datastructures import IntRect, rectangle_union_area


def main() raises:
    var parcels: List[IntRect] = [IntRect(0, 0, 4, 3), IntRect(3, 0, 6, 3)]
    print(rectangle_union_area(parcels), rectangle_union_area([]))
