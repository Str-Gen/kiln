"""Price unweighted and weighted streams on normal and broad exponent ranges."""

from std.benchmark import keep
from std.os import abort
from std.math import ldexp, log
from datastructures import (
    GeometricMean,
    HarmonicMean,
    WeightedGeometricMean,
    WeightedHarmonicMean,
)
from timing import header, measure


def _time[
    w: Int, weighted: Bool, geo: Bool
](label: StringSpan, a: List[Float64], weights: List[Float64]):
    var n = len(a) - 1

    def run(i: Int) {imm a, imm weights} -> Int:
        keep(a)
        keep(weights)
        try:
            comptime if weighted and geo:
                var g = WeightedGeometricMean()
                g.add_all[w](a[1:], weights[1:])
                keep(g)
                return Int(32 * log(g.value()) + 24000.375)
            elif weighted:
                var g = WeightedHarmonicMean()
                g.add_all[w](a[1:], weights[1:])
                keep(g)
                return Int(32 * log(g.value()) + 24000.375)
            elif geo:
                var g = GeometricMean()
                g.add_all[w](a[1:])
                keep(g)
                return Int(32 * log(g.value()) + 24000.375)
            else:
                var g = HarmonicMean()
                g.add_all[w](a[1:])
                keep(g)
                return Int(32 * log(g.value()) + 24000.375)
        except:
            abort("invalid benchmark stream")

    measure(label, n, String("w", w), max(2, 8192 // n), run)


def main():
    header()
    for n in [17, 4099, 65539]:
        for scale in [8, 400]:
            var a = List[Float64](capacity=n + 1)
            var weights = List[Float64](capacity=n + 1)
            for i in range(n + 1):
                var k = 113 * i + 17
                a.append(
                    ldexp(
                        Float64(0.5) + Float64(k * 37 % 997) / 2048,
                        Int32(k * 991 % (2 * scale + 1) - scale),
                    )
                )
                weights.append(
                    ldexp(
                        Float64(0.5) + Float64(k * 53 % 991) / 2048,
                        Int32(k * 701 % (2 * scale + 1) - scale),
                    )
                )
            var suffix = String("-wide" if scale == 400 else "-local")
            comptime for w in [1, 4, 8, 16]:
                _time[w, False, True](String("geo", suffix), a, weights)
                _time[w, False, False](String("harmonic", suffix), a, weights)
                _time[w, True, True](String("weighted-geo", suffix), a, weights)
                _time[w, True, False](
                    String("weighted-harmonic", suffix), a, weights
                )
