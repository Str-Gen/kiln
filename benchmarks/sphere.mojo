"""Time a complete draw and consume all coordinates. See docs/e-series/sphere.md."""

from std.benchmark import black_box, keep
from std.math import isfinite
from std.sys import argv, simd_width_of
from std.time import perf_counter_ns
from datastructures import MT19937, sample_unit_sphere


def _run[d: Int, width: Int]() raises:
    comptime count = 32768
    for sample in range(-2, 7):
        var engine = MT19937(black_box(UInt32(20261223)))
        var squared = Float64(0)
        var first = Float64(0)
        var start = perf_counter_ns()
        for _ in range(count):
            var point = sample_unit_sphere[d, width](engine)
            first += point[0]
            for k in range(d):
                squared += point[k] * point[k]
        keep(squared)
        keep(first)
        var elapsed = perf_counter_ns() - start
        if not (
            isfinite(first)
            and abs(first / count) <= 0.02
            and abs(squared - count) <= 1e-8 + 1e-12 * count
        ):
            raise Error("sphere checksum outside tolerance")
        if sample >= 0:
            print(
                d,
                width,
                sample,
                Float64(elapsed) / count,
                squared,
                first,
                sep=",",
            )


def main() raises:
    """With optional dimension and width, measure just one configuration."""
    var args = argv()
    var single = len(args) != 1
    var dimension = 0
    var lanes = 0
    if single:
        if len(args) != 3:
            raise Error("usage: sphere [dimension width]")
        dimension = atol(args[1])
        lanes = atol(args[2])
    print("mode,width,sample,ns,checksum,first")
    comptime native = simd_width_of[Float64]()
    var measured = False
    comptime for d in [1, 2, 3, 8, 17, 64, 65]:
        if not single or dimension == d:
            comptime for w in [1, 2, 4, 8]:
                comptime if d > 3 or w == 1:
                    if not single or lanes == w:
                        _run[d, w]()
                        measured = True
            comptime if d > 3 and native > 8:
                if not single or lanes == native:
                    _run[d, native]()
                    measured = True
    if not measured:
        raise Error("unsupported sphere benchmark configuration")
