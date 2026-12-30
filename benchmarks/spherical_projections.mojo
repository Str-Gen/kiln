"""Unit-sphere maps with offset inputs and owned outputs."""

from std.benchmark import keep
from std.os import abort
from std.math import abs
from datastructures import (
    SphericalPoint,
    ProjectedPoint,
    Mercator,
    Stereographic,
)
from timing import header, measure


def _token(x: Float64, y: Float64) -> Int:
    return Int(32 * abs(x) + 0.375) + 3 * Int(32 * abs(y) + 0.375)


def _time[
    mode: Int, w: Int
](
    label: StringSpan, sites: List[SphericalPoint], plane: List[ProjectedPoint]
) raises:
    comptime Chart = Mercator if mode < 2 else Stereographic
    var chart: Chart
    comptime if mode < 2:
        chart = Mercator(31.25)
    else:
        chart = Stereographic(SphericalPoint(31.25, -42.5))
    var n = len(sites) - 1

    def run(i: Int) {chart, n, imm sites, imm plane} -> Int:
        try:
            comptime if mode % 2 == 0:
                keep(sites)
                var a = chart.forward_many[w](sites[1:])
                keep(a)
                return _token(a[n // 3].x, a[n // 3].y)
            else:
                keep(plane)
                var b = chart.inverse_many[w](plane[1:])
                keep(b)
                return _token(b[n // 3].longitude(), b[n // 3].latitude())
        except:
            abort("invalid projection benchmark input")

    measure(label, n, String("w", w), max(2, 8192 // n), run)


def main() raises:
    header()
    for n in [17, 4099]:
        var sites = List[SphericalPoint](capacity=n + 1)
        var plane = List[ProjectedPoint](capacity=n + 1)
        for j in range(n + 1):
            var k = 137 * j + 13
            sites.append(
                SphericalPoint(
                    Float64(k * 1423 % 2880 - 1440) / 8,
                    Float64(k * 751 % 1439 - 719) / 8,
                )
            )
            plane.append(
                ProjectedPoint(
                    Float64(k * 349 % 769 - 384) / 128,
                    Float64(k * 331 % 2049 - 1024) / 128,
                )
            )
        comptime for w in [1, 2, 4, 8]:
            _time[0, w]("mercator", sites, plane)
            _time[1, w]("unmercator", sites, plane)
            _time[2, w]("stereo", sites, plane)
            _time[3, w]("unstereo", sites, plane)
