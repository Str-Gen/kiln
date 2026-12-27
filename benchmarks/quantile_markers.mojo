"""Time eight independent quantile streams in groups of w columns."""
from std.benchmark import keep
from datastructures import (
    PSquareQuantiles,
    WeightedPSquareQuantiles,
    PSquareCDF,
)
from timing import header, measure


def _time[
    w: Int, mode: Int
](
    label: StringSpan,
    variant: StringSpan,
    x: List[Float64],
    weights: List[Float64],
    probabilities: List[Float64],
):
    comptime V = SIMD[DType.float64, w]

    def run(rep: Int) {x, weights, probabilities} -> Int:
        try:
            var total = Float64(0)
            for column in range(0, 8, w):
                var offset = V(0)
                comptime for j in range(w):
                    offset[j] = Float64(column + j)
                var values = V(0)
                comptime if mode == 0:
                    var q = PSquareQuantiles[w](probabilities)
                    for i in range(len(x)):
                        q.update(offset + x[i])
                    for j in range(5):
                        values += q.estimate(j)
                    keep(q)
                elif mode == 1:
                    var q = WeightedPSquareQuantiles[w](0.75)
                    for i in range(len(x)):
                        q.update(offset + x[i], weights[i])
                    values = q.estimate()
                    keep(q)
                elif mode == 2:
                    var q = WeightedPSquareQuantiles[w](probabilities)
                    for i in range(len(x)):
                        q.update(offset + x[i], weights[i])
                    for j in range(5):
                        values += q.estimate(j)
                    keep(q)
                else:
                    var q = PSquareCDF[w](12)
                    for i in range(len(x)):
                        q.update(offset + x[i])
                    for j in range(13):
                        var h, p = q.point(j)
                        values += h + p
                    keep(q)
                comptime for j in range(w):
                    total += values[j]
            return Int(total * 1e4)
        except:
            return -999999999

    measure(label, len(x), variant, max(1, 512 // len(x)), run)


def _run[
    w: Int
](
    variant: StringSpan,
    x: List[Float64],
    weights: List[Float64],
    ps: List[Float64],
):
    _time[w, 0]("joint", variant, x, weights, ps)
    _time[w, 1]("weighted", variant, x, weights, ps)
    _time[w, 2]("both", variant, x, weights, ps)
    _time[w, 3]("cdf", variant, x, weights, ps)


def main():
    header()
    var ps: List[Float64] = [0.05, 0.25, 0.5, 0.75, 0.95]
    for n in [13, 65, 257, 1027, 4099]:
        var x = List[Float64](capacity=n)
        var weights = List[Float64](capacity=n)
        var s = UInt64(20261227)
        for _ in range(n):
            s = s * 6364136223846793005 + 1442695040888963407
            x.append(Float64(Int((s >> 32) % 1000003) - 500001) / 4096)
            weights.append(Float64((s >> 16) % 8 + 1) / 4)
        _run[1]("1", x, weights, ps)
        _run[2]("2", x, weights, ps)
        _run[4]("4", x, weights, ps)
        _run[8]("8", x, weights, ps)
