from datastructures import IntRect, rectangle_intersections


def main() raises:
    var rects: List[IntRect] = [
        IntRect(0, 0, 1, 1),
        IntRect(1, 1, 3, 2),
        IntRect(1, 1, 1, 1),
    ]
    var r = rectangle_intersections(rects)
    print(r.peak_active, len(r.pairs))
    for p in r.pairs:
        print(p[0], p[1])
