"""Time weighted paired and univariate summaries and a static raw moment."""
from std.benchmark import keep
from datastructures import WeightedPairedStats, WeightedShape, weighted_moment
from timing import header, measure


def _raw[w: Int](label: StringSpan, x: List[Float64], weights: List[Float64]):
    def raw(rep: Int) {x, weights} -> Int:
        try:
            var answer = weighted_moment[4, w](x, weights)
            keep(answer)
            return Int(answer * 1e5)
        except:
            return -999999999

    measure("raw", len(x), label, max(1, 4096 // len(x)), raw)


def _batch[
    w: Int
](
    label: StringSpan,
    x: List[Float64],
    y: List[Float64],
    weights: List[Float64],
):
    def covariance(rep: Int) {x, y, weights} -> Int:
        try:
            var c = WeightedPairedStats()
            c.update_all[w](x, y, weights)
            keep(c)
            return Int(c.population_covariance() * 1e5)
        except:
            return -999999999

    def shape(rep: Int) {x, weights} -> Int:
        try:
            var a = WeightedShape()
            a.update_all[w](x, weights)
            keep(a)
            return Int((a.skewness() + a.excess_kurtosis()) * 1e5)
        except:
            return -999999999

    measure("covariance", len(x), label, max(1, 4096 // len(x)), covariance)
    measure("shape", len(x), label, max(1, 4096 // len(x)), shape)


def _run(x: List[Float64], y: List[Float64], weights: List[Float64]):
    def covariance(rep: Int) {x, y, weights} -> Int:
        try:
            var c = WeightedPairedStats()
            for i in range(len(x)):
                c.update(x[i], y[i], weights[i])
            keep(c)
            return Int(c.population_covariance() * 1e5)
        except:
            return -999999999

    def shape(rep: Int) {x, weights} -> Int:
        try:
            var a = WeightedShape()
            for i in range(len(x)):
                a.update(x[i], weights[i])
            keep(a)
            return Int((a.skewness() + a.excess_kurtosis()) * 1e5)
        except:
            return -999999999

    measure("covariance", len(x), "stream", max(1, 4096 // len(x)), covariance)
    measure("shape", len(x), "stream", max(1, 4096 // len(x)), shape)
    comptime for w in [1, 2, 4, 8]:
        var label = String(w)
        _raw[w](label, x, weights)
        _batch[w](label, x, y, weights)


def main():
    header()
    for n in [13, 65, 257, 1027, 4099]:
        var x = List[Float64](capacity=n)
        var y = List[Float64](capacity=n)
        var weights = List[Float64](capacity=n)
        var s = UInt64(20261227)
        for _ in range(n):
            s = s * 6364136223846793005 + 1442695040888963407
            x.append(Float64(Int((s >> 32) % 81) - 40) / 8)
            y.append(Float64(Int((s >> 16) % 127) - 63) / 16)
            weights.append(Float64(1 + s % 17) / 4)
        _run(x, y, weights)
