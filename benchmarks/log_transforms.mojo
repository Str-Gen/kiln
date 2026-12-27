"""Time bounded log domain transforms including allocation of batch results."""
from std.benchmark import keep
from datastructures import (
    logistic_sigmoid_many,
    logit_many,
    logaddexp_many,
    logsumexp,
)
from timing import header, measure


def _case[w: Int](x: List[Float64], y: List[Float64], p: List[Float64]):
    var reps = max(1, 4096 // len(x))
    var label = String(w)

    def sigmoid(rep: Int) {x} -> Int:
        try:
            var v = logistic_sigmoid_many[w](x)
            keep(v)
            return Int((v[0] + v[len(v) - 1]) * 1e6)
        except:
            return -999999999

    def odds(rep: Int) {p} -> Int:
        try:
            var v = logit_many[w](p)
            keep(v)
            return Int((v[0] + v[len(v) - 1]) * 1e6)
        except:
            return -999999999

    def pair(rep: Int) {x, y} -> Int:
        try:
            var v = logaddexp_many[w](x, y)
            keep(v)
            return Int((v[0] + v[len(v) - 1]) * 1e6)
        except:
            return -999999999

    def total(rep: Int) {x} -> Int:
        try:
            var r = logsumexp[w](x)
            keep(r)
            return Int(r * 1e6)
        except:
            return -999999999

    measure("sigmoid", len(x), label, reps, sigmoid)
    measure("logit", len(x), label, reps, odds)
    measure("pair", len(x), label, reps, pair)
    measure("sum", len(x), label, reps, total)


def main():
    header()
    for n in [13, 65, 257, 1027, 4099]:
        var u = UInt64(20261230)
        var x = List[Float64](capacity=n)
        var y = List[Float64](capacity=n)
        var p = List[Float64](capacity=n)
        for _ in range(n):
            u = u * 6364136223846793005 + 1442695040888963407
            x.append(Float64(Int((u >> 32) % 22001) - 11000) / 2048)
            y.append(Float64(Int((u >> 13) % 22001) - 11000) / 2048)
            p.append(Float64(1 + u % 1048575) / 1048576)
        comptime for w in [1, 2, 4, 8]:
            _case[w](x, y, p)
