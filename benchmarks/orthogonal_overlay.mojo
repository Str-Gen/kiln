"""Exact region overlays, separating construction and fused measures."""

from std.benchmark import keep
from std.os import abort
from datastructures import IntRect, OrthogonalPolygonSet
from timing import header, measure


def _run(n: Int, form: Int) raises:
    var left = List[IntRect](capacity=n)
    var right = List[IntRect](capacity=n)
    for i in range(n):
        if form == 0:
            left.append(IntRect(0, 2 * i, 2 * n, 2 * i + 1))
            right.append(IntRect(2 * i, 0, 2 * i + 1, 2 * n))
        elif form == 1:
            left.append(IntRect(0, 4 * i, 128, 4 * i + 3))
            right.append(IntRect(0, 4 * i + 1, 128, 4 * i + 4))
        elif form == 2:
            var y = (37 * i) % 59
            left.append(IntRect(4 * i, y, 4 * i + 3, y + 7))
            right.append(IntRect(4 * i + 1, y + 1, 4 * i + 4, y + 11))
        else:
            var x = (31 * i) % n
            var y = (73 * i) % n
            left.append(IntRect(x, y, x + 7, y + 11))
            right.append(IntRect(y, x, y + 11, x + 7))
    var prefix = String(["grid-", "bands-", "stagger-", "cloud-"][form])
    var steps = 1 + 4096 // (n * n if form == 0 else n)

    def build(i: Int) {imm left} -> Int:
        try:
            var a = OrthogonalPolygonSet.from_rectangles(left)
            keep(a)
            return a.area()
        except:
            abort("construction")

    measure(String(prefix, "build"), n, "tiles", 1 + 2048 // n, build)
    var a = OrthogonalPolygonSet.from_rectangles(left)
    var b = OrthogonalPolygonSet.from_rectangles(right)
    comptime for op in range(4):
        comptime name = ["union", "intersection", "difference", "xor"][op]

        def combine(i: Int) {imm a, imm b} -> Int:
            try:
                var c: OrthogonalPolygonSet
                comptime if op == 0:
                    c = a.union(b)
                elif op == 1:
                    c = a.intersection(b)
                elif op == 2:
                    c = a.difference(b)
                else:
                    c = a.symmetric_difference(b)
                keep(c)
                return c.area()
            except:
                abort("overlay")

        measure(String(prefix, name), n, "tiles", steps, combine)
        comptime if op != 0:

            def fused(i: Int) {imm a, imm b} -> Int:
                keep(a)
                keep(b)
                comptime if op == 1:
                    return a.intersection_area(b)
                elif op == 2:
                    return a.difference_area(b)
                else:
                    return a.symmetric_difference_area(b)

            measure(String(prefix, name), n, "query", steps, fused)

    def exists(i: Int) {imm a, imm b} -> Int:
        keep(a)
        keep(b)
        return Int(a.intersects(b))

    measure(String(prefix, "overlap"), n, "query", steps, exists)


def main() raises:
    header()
    _run(9, 0)
    _run(65, 0)
    for form in range(1, 4):
        _run(33, form)
        _run(257, form)
