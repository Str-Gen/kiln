"""Exact digit construction, prefix recovery and finite quadrature."""

from std.benchmark import keep
from std.math import abs, exp, round
from datastructures import (
    EngelExpansion,
    LurothExpansion,
    MT19937,
    QuadratureResult,
    QuadratureStatus,
    SIMDSquareIntegrand,
    integrate_unit_square,
    monte_carlo_box,
)
from timing import header, measure


def _series(n: Int) raises:
    var value = 1 - Float64(1) / Float64(1 << n)
    var engel = EngelExpansion(value)
    var luroth = LurothExpansion(value)
    if not (
        engel.is_exact()
        and luroth.is_exact()
        and len(engel) == n
        and len(luroth) == n + 1
    ):
        raise Error("unexpected expansion")
    if (
        engel.prefix().to_float64() != value
        or luroth.prefix().to_float64() != value
    ):
        raise Error("unexpected prefix")

    comptime for other in [False, True]:

        def build(i: Int) {value} -> Int:
            try:
                comptime if other:
                    var x = LurothExpansion(value)
                    keep(x)
                    return len(x)
                else:
                    var x = EngelExpansion(value)
                    keep(x)
                    return len(x)
            except:
                return -1

        def fold(i: Int) {imm engel, imm luroth} -> Int:
            var x = luroth.prefix() if other else engel.prefix()
            keep(x)
            return x.numerator().bit_length() + x.denominator().bit_length()

        comptime name = "luroth" if other else "engel"
        measure(name, n, "native", 512, build)
        measure(name + "-prefix", n, "native", 512, fold)


@fieldwise_init
struct _Decay(SIMDSquareIntegrand):
    var k: Float64

    def evaluate[
        w: Int
    ](self, x: SIMD[.float64, w], y: SIMD[.float64, w]) -> SIMD[.float64, w]:
        return exp(-self.k * x) * exp(-self.k * y)


def _square(n: Int) raises:
    var k = Float64(n)
    var exact = ((1 - exp(-k)) / k) ** 2

    def decay(x: Float64, y: Float64) {k} -> Float64:
        return exp(-k * x) * exp(-k * y)

    var base = integrate_unit_square(decay)
    if (
        base.status != QuadratureStatus.converged
        or abs(base.value - exact) > 2e-11
    ):
        raise Error("scalar integration failed")
    comptime for w in [0, 1, 2, 4, 8]:

        def integrate(i: Int) {k, decay} -> Int:
            try:
                var r: QuadratureResult
                comptime if w == 0:
                    r = integrate_unit_square(decay)
                else:
                    r = integrate_unit_square[w](_Decay(k))
                keep(r)
                if r.status != QuadratureStatus.converged:
                    return -1
                return Int(round(r.value * 1e9))
            except:
                return -1

        if integrate(0) != Int(round(base.value * 1e9)):
            raise Error("square integration failed")
        measure(
            "square", n, "scalar" if w == 0 else "w" + String(w), 12, integrate
        )


def _box(n: Int):
    def height(p: Array[Float64, 2]) -> Float64:
        return p[0] + p[1] * p[1]

    def estimate(i: Int) {n} -> Int:
        var stream = MT19937(UInt32(20261230 + i))
        var lo: Array[Float64, 2] = [0, 0]
        var hi: Array[Float64, 2] = [1, 1]
        try:
            var r = monte_carlo_box(height, lo, hi, stream, samples=n)
            keep(r)
            return (
                Int(round(r.value * 1e9))
                + Int(round(r.standard_error * 1e9))
                + Int(stream.next_word())
            )
        except:
            return -1

    measure("box", n, "native", max(2, 32768 // n), estimate)


def main() raises:
    header()
    for n in [3, 7, 17, 31]:
        _series(n)
    for k in [1, 4, 8, 16]:
        _square(k)
    for count in [16, 256, 4096, 65536]:
        _box(count)
