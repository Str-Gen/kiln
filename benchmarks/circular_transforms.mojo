"""Price prepared periodic products, lag sums and energy separately from setup."""

from std.benchmark import keep
from std.math import abs
from std.os import abort
from datastructures import CircularPlan, RealFFTPlan, ConvolutionPlan
from timing import header, measure


def _consume(x: Float64) -> Int:
    return Int(abs(x) * 32 + 0.375)


def _run[w: Int](n: Int) raises:
    var reps = max(2, 8192 // n)
    var tag = String("w", w)
    var x: List[Float64] = [0]
    var y: List[Float64] = [0]
    for i in range(n):
        x.append(Float64(37 * i % 29 - 14) / 8)
        y.append(Float64((i * i + 11 * i) % 31 - 15) / 16)
    var a = ImmSpan(x)[1:]
    var b = ImmSpan(y)[1:]

    def plan(i: Int) {n} -> Int:
        try:
            var p = CircularPlan[w](n)
            keep(p)
            return len(p)
        except:
            abort("periodic plan")

    measure("plan", n, tag, reps, plan)

    var p = CircularPlan[w](n)
    var dst = List[Float64](length=n, fill=0)

    def cyclic(i: Int) {mut p, imm a, imm b, mut dst, n} -> Int:
        try:
            p.convolve_into(a, b, dst)
            keep(dst)
            return _consume(dst[n // 3])
        except:
            abort("periodic convolution")

    measure("cyclic", n, tag, reps, cyclic)

    def lag(i: Int) {mut p, imm a, imm b, mut dst, n} -> Int:
        try:
            p.correlate_into(a, b, dst)
            keep(dst)
            return _consume(dst[n // 3])
        except:
            abort("periodic correlation")

    measure("lag", n, tag, reps, lag)

    var q = ConvolutionPlan[w](n)
    var m = min(65, n // 2)
    var h = n - m + 1

    def linear(i: Int) {mut q, imm a, imm b, mut dst, n, h, m} -> Int:
        try:
            q.correlate_into(a[:h], b[:m], dst)
            keep(dst)
            return _consume(dst[n // 3])
        except:
            abort("linear correlation")

    measure("linear", n, tag, reps, linear)

    var r = RealFFTPlan[w](n)
    var bins = List[Float64](length=r.bins(), fill=0)

    def energy(i: Int) {mut r, imm a, mut bins, n} -> Int:
        try:
            r.energy_into(a, bins)
            keep(bins)
            return _consume(bins[n // 3])
        except:
            abort("spectrum")

    measure("energy", n, tag, reps, energy)


def main() raises:
    header()
    for n in [16, 257, 1000, 1024, 4093, 8192]:
        comptime for w in [1, 2, 4, 8]:
            _run[w](n)
