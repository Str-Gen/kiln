"""Time transformations and distances on borrowed, offset input spans."""
from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.testing import assert_equal
from std.time import perf_counter_ns
from datastructures import (
    simplify_polyline,
    densify_polyline,
    discrete_frechet_distance,
    directed_hausdorff_distance,
    discrete_hausdorff_distance,
)
from polyline_inputs import path, tolerance, limit
from value_timing import header


def _measure(
    mode: Int,
    n: Int,
    width: Int,
    sample: Int,
    operation: Some[def() raises -> Int],
) raises:
    var reps = max(2, 32768 // (n * (n if mode % 5 >= 2 else 1)))
    var checksum = 0
    var started = perf_counter_ns()
    for _ in range(reps):
        var value = operation()
        keep(value)
        checksum += value
    var elapsed = perf_counter_ns() - started
    keep(checksum)
    if sample >= 0:
        print(
            mode,
            n,
            width,
            sample,
            reps,
            Float64(elapsed) / Float64(reps),
            checksum,
            sep=",",
        )


def _run(g: Int, n: Int) raises:
    var x = path(g, n, 0)
    var y = path(g, n + 3, 1)
    var a = ImmSpan(x)[1:]
    var b = ImmSpan(y)[1:]
    var tol = tolerance(g)
    var bound = limit(g)
    var f = discrete_frechet_distance(a, b)
    var h = directed_hausdorff_distance(a, b)
    var s = discrete_hausdorff_distance(a, b)
    comptime for w in [2, 4, 8, 16]:
        assert_equal(discrete_frechet_distance[w](a, b), f)
        assert_equal(directed_hausdorff_distance[w](a, b).squared, h.squared)
        assert_equal(discrete_hausdorff_distance[w](a, b).squared, s.squared)

    def simplify() raises {a, tol} -> Int:
        var ids = simplify_polyline(black_box(a), tol)
        keep(ids)
        return 17 * len(ids) + a[ids[len(ids) // 2]].x

    def densify() raises {a, bound} -> Int:
        var p = densify_polyline(black_box(a), bound)
        keep(p)
        return 17 * len(p) + Int(round(p[len(p) // 2].coords[0] * 16))

    for sample in range(-2, 7):
        _measure(g * 5, n, 1, sample, simplify)
        _measure(g * 5 + 1, n, 1, sample, densify)
        for turn in range(5):
            comptime for i in range(5):
                if (turn + sample + 2) % 5 == i:
                    comptime w = 1 << i

                    def traverse() raises {a, b} -> Int:
                        var d = discrete_frechet_distance[w](
                            black_box(a), black_box(b)
                        )
                        return Int(round(8192 * d))

                    def directed() raises {a, b} -> Int:
                        var d = directed_hausdorff_distance[w](
                            black_box(a), black_box(b)
                        )
                        keep(d)
                        return Int(round(8192 * d.distance()))

                    def symmetric() raises {a, b} -> Int:
                        var d = discrete_hausdorff_distance[w](
                            black_box(a), black_box(b)
                        )
                        keep(d)
                        return Int(round(8192 * d.distance()))

                    _measure(g * 5 + 2, n, w, sample, traverse)
                    _measure(g * 5 + 3, n, w, sample, directed)
                    _measure(g * 5 + 4, n, w, sample, symmetric)


def main() raises:
    header()
    for g in [0, 1, 2, 3, 10, 11]:
        for n in [13, 67, 257, 1027]:
            _run(g, n)
