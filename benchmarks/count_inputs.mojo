"""Probability and integer thresholds on shifted count-law fixtures."""
from std.math import ldexp


struct CountInputs(Movable):
    var family: Int
    var group: Int
    var a: Float64
    var b: Float64
    var c: Float64
    var k: List[Int]
    var p: List[Float64]

    def __init__(out self, m: Int, g: Int, n: Int):
        self.family = m
        self.group = g
        self.k = List[Int](length=n + 1, fill=0)
        self.p = List[Float64](length=n + 1, fill=0)
        var prob: List[Float64] = [
            0.375,
            0.875,
            0.021,
            0.5,
            0.0009765625,
            0.999999999999,
            0.1125,
            0.625,
        ]
        var r: List[Float64] = [5, 0.25, 10, 1, 1.5, 2.25, 70, 12.5]
        self.a = r[g] if m == 2 else prob[g]
        self.b = prob[g]
        self.c = 0
        var first = 0
        var last = 65
        if m == 0:
            last = 1
        elif m == 3:
            var a: List[Int] = [11, 7, 67, 22, 171, 13, 150, 29]
            var b: List[Int] = [23, 24, 71, 15, 212, 190, 408, 31]
            var c: List[Int] = [50, 27, 83, 60, 650, 733, 440, 64]
            self.a = Float64(a[g])
            self.b = Float64(b[g])
            self.c = Float64(c[g])
            first = max(0, a[g] + b[g] - c[g])
            last = min(a[g], b[g])
        elif g == 2 or g == 4 or g == 6:
            last = 6200 if g == 4 else 1587
        for i in range(n):
            var p = Float64(1 + (211 * i + 57 * g + 139) % 1031) / 1033
            if g >= 4 and g <= 6 and i % 3 != 0:
                p = ldexp(p, -Int32(1 + (i * 29 + 17) % 974))
            self.k[i + 1] = first + (71 * i + 11 * g + 3) % (last - first + 1)
            self.p[i + 1] = p
