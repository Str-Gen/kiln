"""Spherical positions and batch kernels with prepared inputs."""

from std.benchmark import keep
from std.math import abs
from std.os import abort
from datastructures import SphericalPoint, GreatCircleArc
from timing import header, measure


def _digest(total: Float64) -> Int:
    return Int(abs(total) * 64 + 0.4375)


def _run(n: Int) raises:
    var start = SphericalPoint(121.5, -15.25)
    var end = SphericalPoint(-53.75, 35)
    var arc = GreatCircleArc(start, end)
    var pts = List[SphericalPoint](capacity=n)
    var times = List[Float64](capacity=n)
    for i in range(n):
        var x = Float64((i * 1423 + 917) % 2881 - 1440) / 8
        var y = Float64((i * 751 + 317) % 1441 - 720) / 8
        pts.append(SphericalPoint(x, y))
        times.append((Float64(i % 256) + 0.5) / 256)
    var steps = 1 + 16384 // n

    def setup(i: Int) {imm pts, start, n} -> Int:
        try:
            var path = GreatCircleArc(start, pts[i % n])
            keep(path)
            return _digest(path.angle())
        except:
            abort("arc")

    measure("prepare", n, "one", 8192, setup)

    comptime for w in [1, 2, 4, 8]:

        def distance_batch(i: Int) {imm pts, start, n} -> Int:
            try:
                var distances = start.distances[w](pts)
                keep(distances)
                var total: Float64 = 0
                for d in distances:
                    total += d
                return _digest(total)
            except:
                abort("distance")

        measure("distance", n, String("w", w), steps, distance_batch)

        def sample(i: Int) {imm times, arc} -> Int:
            try:
                var points = arc.sample[w](times)
                keep(points)
                var total: Float64 = 0
                for p in points:
                    total += p.latitude() + 0.25 * p.longitude()
                return _digest(total)
            except:
                abort("sample")

        measure("sample", n, String("w", w), steps, sample)

    comptime for op in range(3):
        comptime name = ["bearing", "cross", "segment"][op]

        def queries(i: Int) {imm pts, start, arc} -> Int:
            try:
                keep(pts)
                var total: Float64 = 0
                for p in pts:
                    comptime if op == 0:
                        total += start.initial_bearing(p)
                    elif op == 1:
                        total += arc.cross_track(p)
                    else:
                        total += arc.distance_to(p)
                return _digest(total)
            except:
                abort("query")

        measure(name, n, "scalar", steps, queries)


def main() raises:
    header()
    _run(7)
    _run(257)
    _run(4099)
