"""Price packed transforms separately from repeated filtering."""

from std.benchmark import keep
from std.os import abort
from std.math import abs
from datastructures import haar_analysis, haar_synthesis, HaarPyramid
from timing import header, measure


def _time[
    w: Int, mode: Int
](label: StringSpan, a: List[Float64], p: HaarPyramid[w]):
    var n = len(a) - 1

    def run(i: Int) {imm a, imm p, n} -> Int:
        try:
            comptime if mode == 0:
                keep(a)
                var x = haar_analysis[w](a[1:])
                keep(x)
                return Int(32 * abs(x[n // 3]) + 0.375)
            elif mode == 1:
                keep(a)
                var x = haar_synthesis[w](a[1:])
                keep(x)
                return Int(32 * abs(x[n // 3]) + 0.375)
            elif mode == 2:
                keep(a)
                var q = HaarPyramid[w](a[1:])
                keep(q)
                return Int(32 * abs(q.coefficients()[n // 3]) + 0.375)
            elif mode == 3:
                keep(p)
                var x = p.reconstruct()
                keep(x)
                return Int(32 * abs(x[n // 3]) + 0.375)
            else:
                keep(p)
                var x = p.threshold[mode == 5](1.123)
                keep(x)
                return Int(32 * abs(x[n // 3]) + 0.375)
        except:
            abort("invalid Haar benchmark")

    measure(label, n, String("w", w), max(2, 32768 // n), run)


def main() raises:
    header()
    for n in [17, 4099, 65539]:
        var a = List[Float64](capacity=n + 1)
        a.append(0)
        for i in range(n):
            a.append(Float64((i * 71 + i * i * 13 + 23) % 251 - 125) / 8)
        comptime for w in [1, 4, 8, 16]:
            var p = HaarPyramid[w](a[1:])
            _time[w, 0]("analysis", a, p)
            _time[w, 1]("synthesis", a, p)
            _time[w, 2]("pyramid", a, p)
            _time[w, 3]("restore", a, p)
            _time[w, 4]("hard", a, p)
            _time[w, 5]("soft", a, p)
