"""Time bounded searches and steps with supplied gradients."""
from std.benchmark import keep
from datastructures import (
    brent_minimum,
    gradient_descent_step,
    Nesterov,
    ContinuousObjective,
    random_search,
)
from timing import header, measure


@fieldwise_init
struct _Bowl(ContinuousObjective):
    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        return x[0] * x[0] + x[1] * x[1]


def _case[w: Int](n: Int):
    var reps = max(1, 4096 // n)
    var label = String(w)
    var x = List[Float64]()
    var g = List[Float64]()
    for i in range(n):
        x.append(Float64(i % 53 - 20) / 8)
        g.append(2 * x[i])

    def plain(rep: Int) {x, g, n} -> Int:
        try:
            var y = gradient_descent_step[w](x, g, 0.125)
            keep(y)
            return Int(y[n - 1] * 4096)
        except:
            return -999999

    def accelerated(rep: Int) {x, g, n} -> Int:
        try:
            var state = Nesterov[w](x, 0.125, 0.5)
            state.step(g)
            keep(state)
            return Int(state.position()[n - 1] * 4096)
        except:
            return -999999

    measure("gradient", n, label, reps, plain)
    measure("nesterov", n, label, reps, accelerated)
    comptime if w == 1:

        def bounded(rep: Int) {n} -> Int:
            var score = 0
            try:
                for i in range(n):
                    var c = Float64(i % 53 - 20) / 8

                    def f(x0: Float64) {c} -> Float64:
                        var d = x0 - c
                        return d * d * (1 + d * d)

                    var result = brent_minimum(f, -3, 5)
                    keep(result)
                    score += Int(result.x * 4096 + 16384.5)
            except:
                return -999999
            return score

        def search(rep: Int) {n} -> Int:
            try:
                var f = _Bowl()
                var lo: List[Float64] = [-2, -1]
                var hi: List[Float64] = [2, 3]
                var r = random_search(
                    f, lo, hi, max_evaluations=n, seed=UInt64(20261227 + rep)
                )
                keep(r)
                return Int(r.score * 1e8)
            except:
                return -999999

        measure("brent", n, label, max(1, 512 // n), bounded)
        measure("random", n, label, max(1, 512 // n), search)


def main():
    header()
    for n in [13, 65, 257, 1027, 4099]:
        comptime for w in [1, 2, 4, 8]:
            _case[w](n)
