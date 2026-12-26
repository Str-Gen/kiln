"""Small independent path and exact squared-distance fixtures."""
from datastructures import IntPoint


def path(n: Int, seed: Int) -> List[IntPoint]:
    # Poison both ends so an off-by-one error in the borrowed span
    # cannot accidentally count a plausible extra vertex.
    var p = List[IntPoint]()
    p.append(IntPoint(Int.min, 0))
    for i in range(n):
        var x = ((i + seed) * 67 + i * i * 41 + seed * seed) % 97 - 48
        var y = ((i + seed) * 31 + i * seed * 7 + seed * seed) % 61 - 30
        if i and i % 7 == 0:
            p.append(p[i].copy())
        else:
            p.append(IntPoint(x, y))
    p.append(IntPoint(Int.max, 0))
    return p^


def distance2(a: IntPoint, b: IntPoint) -> Int:
    return (a.x - b.x) ** 2 + (a.y - b.y) ** 2
