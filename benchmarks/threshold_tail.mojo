"""Exact threshold summaries and return levels with fixed selection rates."""

from std.benchmark import keep
from std.math import abs
from std.os import abort
from datastructures import ThresholdTail, ParetoTail
from timing import header, measure


def _run(n: Int, hits: Int) raises:
    var xs = List[Float64](capacity=n)
    var times = List[Float64](capacity=n)
    var state = UInt64(20261230)
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        var x = Float64(1 + ((state >> 40) & 4095)) / 32
        if hits == 8 and ((state >> 32) & 7) == 0:
            x *= 16
        xs.append(0 if i % 17 == 0 else (x if Int(state >> 60) < hits else -x))
        times.append(Float64(1 << (7 + i % 17)))
    var prefix = String("p", hits, "-")
    var steps = 1 + 16384 // n
    var a = ThresholdTail(0)
    a.update_all[8](xs)
    var law = a.fit()
    var shifted = ParetoTail(-10, 0.5, -1, 10)
    comptime for w in [1, 4, 8, 16]:

        def collect(i: Int) {imm xs} -> Int:
            try:
                var acc = ThresholdTail(0)
                acc.update_all[w](xs)
                keep(acc)
                return acc.count() + len(acc)
            except:
                abort("update")

        measure(String(prefix, "update"), n, String("w", w), steps, collect)

        def select(i: Int) {imm xs, imm a} -> Int:
            try:
                var chosen = a.select[w](xs)
                keep(chosen)
                return len(chosen)
            except:
                abort("select")

        measure(String(prefix, "select"), n, String("w", w), steps, select)

    def estimate(i: Int) {imm a} -> Int:
        try:
            keep(a)
            var f = a.fit()
            keep(f)
            return Int(64 * (f.scale() + f.shape()) + 0.375)
        except:
            abort("fit")

    measure(String(prefix, "fit"), n, "moments", 256, estimate)
    comptime for w in [1, 4, 8]:

        def levels(i: Int) {imm times, law} -> Int:
            try:
                var result = law.return_levels[w](times)
                keep(result)
                var total: Float64 = 0
                for x in result:
                    total += x
                return Int(total * 16 + 0.375)
            except:
                abort("levels")

        measure(String(prefix, "levels"), n, String("w", w), steps, levels)
        comptime if w == 4:
            if hits == 1:

                def bounded(i: Int) {imm times, shifted} -> Int:
                    try:
                        var result = shifted.return_levels[w](times)
                        keep(result)
                        var total: Float64 = 0
                        for x in result:
                            total += x
                        return Int(abs(total) * 16 + 0.375)
                    except:
                        abort("endpoint")

                measure("bounded", n, String("w", w), steps, bounded)


def main() raises:
    header()
    for n in [257, 4099, 65539]:
        for hits in [1, 8, 15]:
            _run(n, hits)
