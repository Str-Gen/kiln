"""Measure density replay and retained tail construction plus queries."""
from std.benchmark import keep
from datastructures import StreamingDensity, TailStats
from timing import header, measure


def _density[
    w: Int, weighted: Bool
](
    name: StringSpan,
    label: StringSpan,
    x: List[Float64],
    weights: List[Float64],
):
    comptime V = SIMD[DType.float64, w]

    def run(rep: Int) {x, weights} -> Int:
        try:
            var total = Float64(0)
            for column in range(0, 8, w):
                var offsets = V(0)
                comptime for j in range(w):
                    offsets[j] = Float64(column + j)
                var h = StreamingDensity[w](13, 32)
                for i in range(len(x)):
                    comptime if weighted:
                        h.update(offsets + x[i], weights[i])
                    else:
                        h.update(offsets + x[i])
                var sum = V(0)
                for i in range(len(h)):
                    var edge, p = h.bin(i)
                    sum += edge * p
                keep(h)
                for j in range(w):
                    total += sum[j]
            return Int(total * 1e4)
        except:
            return -999999999

    measure(name, len(x), label, max(1, 1024 // len(x)), run)


def _tail[upper: Bool](name: StringSpan, x: List[Float64]):
    def run(rep: Int) {x} -> Int:
        try:
            var t = TailStats(len(x) // 8 + 2, upper=upper)
            for value in x:
                t.update(value)
            var q = t.snapshot()
            var p = Float64(0.9375 if upper else 0.0625)
            var y = q.quantile(p) + q.mean(p, fractional=False)
            keep(q)
            return Int(y * 1e4)
        except:
            return -999999999

    measure(name, len(x), "1", max(1, 1024 // len(x)), run)


def main():
    header()
    for n in [13, 65, 257, 1027, 4099]:
        var x = List[Float64](capacity=n)
        var weights = List[Float64](capacity=n)
        var s = UInt64(20261227)
        for _ in range(n):
            s = s * 6364136223846793005 + 1442695040888963407
            x.append(Float64(Int((s >> 32) % 201) - 100) / 8)
            weights.append(Float64(1 + s % 13) / 4)
        comptime for w in [1, 2, 4, 8]:
            var label = String(w)
            _density[w, False]("density", label, x, weights)
            _density[w, True]("weighted", label, x, weights)
        _tail[False]("lower", x)
        _tail[True]("upper", x)
