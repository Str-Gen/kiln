"""Time point and column fills, projection and reduction of the same table."""

from std.benchmark import black_box, keep
from std.collections import Array, ImmSpan
from std.math import inf, nan

from datastructures import (
    BinWindow,
    CountBins,
    ExcludedMass,
    Histogram,
    HistogramReduction,
    HistogramAxis,
    MatrixView,
    WeightedBins,
    fill_histogram,
    project_histogram,
    reduce_histogram,
)
from value_timing import header, measure


struct Observations(Movable):
    """Three rows shifted by one element, with signed dyadic weights."""

    var axes: Array[HistogramAxis, 3]
    var coords: List[Float64]
    var weights: List[Float64]

    def __init__(out self, n: Int, mode: Int) raises:
        self.axes = [
            HistogramAxis(32, 0, 32),
            HistogramAxis(16, 0, 16),
            HistogramAxis(8, 0, 8),
        ]
        self.coords = List[Float64](length=3 * n + 1, fill=0)
        self.weights = List[Float64](length=n, fill=0)
        var state = UInt64(20261226)
        for i in range(n):
            for d in range(3):
                state = state * 6364136223846793005 + 1442695040888963407
                var count = 32 >> d
                var x = (
                    Float64(Int((state >> 32) % UInt64(4 * count + 8)) - 4) / 4
                )
                if mode == 1 and i % 17 != 0:
                    x = 1
                if mode == 2 and (i + d) % 7 == 0:
                    x = nan[.float64]()
                if mode == 2 and (i + d) % 11 == 0:
                    x = inf[.float64]()
                self.coords[1 + d * n + i] = x
            self.weights[i] = Float64(i % 13 - 6) / 8

    def points(self) raises -> Histogram[3]:
        var h = Histogram[3](self.axes)
        var n = len(self.weights)
        for i in range(n):
            _ = h.fill(
                [
                    self.coords[1 + i],
                    self.coords[1 + n + i],
                    self.coords[1 + 2 * n + i],
                ]
            )
        return h^

    def counts[w: Int](self) raises -> Histogram[3]:
        var h = Histogram[3](self.axes)
        var m = MatrixView(ImmSpan(self.coords), 3, len(self.weights), offset=1)
        _ = fill_histogram[w](h, m)
        return h^

    def weighted[w: Int](self) raises -> Histogram[3, WeightedBins]:
        var h = Histogram[3, WeightedBins](self.axes)
        var m = MatrixView(ImmSpan(self.coords), 3, len(self.weights), offset=1)
        _ = fill_histogram[w](h, m, self.weights)
        return h^


def crop[w: Int](h: Histogram[3]) raises -> HistogramReduction[3, CountBins]:
    return reduce_histogram[w](
        h,
        [BinWindow(1, 30, 3), BinWindow(2, 16, 2), BinWindow(0, 8, 2)],
        [ExcludedMass.to_flows, ExcludedMass.discard, ExcludedMass.to_flows],
    )


def query[w: Int](a: Observations, h: Histogram[3], op: Int) raises -> UInt64:
    match op:
        case 0:
            var dst = a.points()
            keep(dst)
            return dst.at([1, 1, 1])
        case 1:
            var dst = a.counts[w]()
            keep(dst)
            return dst.at([1, 1, 1])
        case 2:
            var dst = a.weighted[w]()
            keep(dst)
            return UInt64(dst.at([1, 1, 1]).sum_squares * 64)
        case 3:
            var dst = project_histogram[w](h, [2, 0])
            keep(dst)
            return dst.at([1, 1])
        case _:
            var dst = crop[w](h)
            keep(dst)
            return dst.bins.at([1, 1, 1])


def main() raises:
    header()
    comptime widths = [1, 2, 4, 8, 16]
    for n in [257, 4099, 65521]:
        for mode in range(2):
            var a = Observations(n, mode)
            var h = a.points()
            for op in range(5):
                var count = 1 if op == 0 else comptime (len(widths))
                for sample in range(-2, 7):
                    for turn in range(count):
                        comptime for j in range(len(widths)):
                            if (turn + sample + 2) % count == j:
                                comptime w = widths[j]

                                def run() raises {a, h, op} -> UInt64:
                                    return query[w](
                                        black_box(a), black_box(h), op
                                    )

                                measure(10 * op + mode, n, w, sample, run)
