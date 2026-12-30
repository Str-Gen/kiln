"""Reusable Fourier and convolution plans, with construction priced separately."""

from std.benchmark import keep
from std.complex import ComplexFloat64 as C
from std.math import abs
from std.os import abort
from datastructures import FFTPlan, RealFFTPlan, ConvolutionPlan
from timing import header, measure


def _consume(x: Float64) -> Int:
    return Int(abs(x) * 32 + 0.375)


def _run[w: Int](n: Int) raises:
    var reps = max(2, 8192 // n)
    var tag = String("w", w)
    var z = List[C](capacity=n)
    var x = List[Float64](capacity=n)
    var y = List[Float64](capacity=n)
    for i in range(n):
        x.append(Float64(37 * i % 29 - 14) / 8)
        y.append(Float64((i * i + 11 * i) % 31 - 15) / 16)
        z.append(C(x[i], y[i]))

    def plan(i: Int) {n} -> Int:
        try:
            var p = FFTPlan[w](n)
            keep(p)
            return len(p)
        except:
            abort("complex plan")

    measure("plan", n, tag, reps, plan)
    var fft = FFTPlan[w](n)
    var outbuf = List[C](length=n, fill=C(0))

    def forward(i: Int) {mut fft, imm z, mut outbuf, n} -> Int:
        try:
            fft.forward_into(z, outbuf)
            keep(outbuf)
            return _consume(outbuf[n // 3].re)
        except:
            abort("complex forward")

    def inverse(i: Int) {mut fft, imm z, mut outbuf, n} -> Int:
        try:
            fft.inverse_into(z, outbuf)
            keep(outbuf)
            return _consume(outbuf[n // 3].im)
        except:
            abort("complex inverse")

    measure("forward", n, tag, reps, forward)
    measure("inverse", n, tag, reps, inverse)
    var r = RealFFTPlan[w](n)
    var bins = List[C](length=r.bins(), fill=C(0))
    var realbuf = List[Float64](length=n, fill=0)

    def spectrum(i: Int) {mut r, imm x, mut bins, n} -> Int:
        try:
            r.forward_into(x, bins)
            keep(bins)
            return _consume(bins[n // 3].im)
        except:
            abort("real forward")

    measure("real", n, tag, reps, spectrum)

    def recovered(i: Int) {mut r, imm bins, mut realbuf, n} -> Int:
        try:
            r.inverse_into(bins, realbuf)
            keep(realbuf)
            return _consume(realbuf[n // 3])
        except:
            abort("real inverse")

    measure("recover", n, tag, reps, recovered)
    var conv = ConvolutionPlan[w](n)
    var m = min(65, n // 2)
    var h = n - m + 1

    def product(i: Int) {mut conv, imm x, imm y, mut realbuf, n, h, m} -> Int:
        try:
            conv.apply_into(x[:h], y[:m], realbuf)
            keep(realbuf)
            return _consume(realbuf[n // 3])
        except:
            abort("convolution")

    measure("product", n, tag, reps, product)


def main() raises:
    header()
    for n in [16, 257, 1000, 1024, 4093, 8192]:
        comptime for w in [1, 4, 8]:
            _run[w](n)
