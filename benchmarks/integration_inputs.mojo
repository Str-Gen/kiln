"""Deterministic integrands shared by the four quadrature benchmarks."""

from std.math import cos, exp, sqrt
from datastructures import (
    SIMDIntegrand,
    QuadratureError,
    QuadratureResult,
    KronrodResult,
    OouraFourier,
    gauss_kronrod,
    gauss_hermite,
    sinh_sinh,
)


@fieldwise_init
struct Shape(ImplicitlyCopyable, SIMDIntegrand):
    var mode: Int
    var i: Int

    def evaluate[w: Int](self, x: SIMD[.float64, w]) -> SIMD[.float64, w]:
        var beta = Float64(self.i + 1) / 16
        if self.mode == 0:
            return exp((x - 1) * beta)
        if self.mode == 1:
            return cos(x * (4 * beta))
        if self.mode == 2:
            var k = Float64(4 + (self.i % 64) * 3)
            var z = (x - Float64(self.i % 17 - 8) / 16) * k
            return k / (1 + z * z)
        if self.mode == 3:
            return exp(x * (beta / 4))
        if self.mode == 4:
            return cos(x * beta)
        if self.mode == 5:
            return 1 / (1 + beta * x * x)
        if self.mode <= 8:
            var t = x * beta
            if self.mode == 6:
                return exp(-t * t)
            var y = 1 / (1 + t * t)
            if self.mode == 7:
                return beta * y
            return beta * y * y
        if self.mode == 9:
            return exp(-x)
        if self.mode == 10:
            return 1 / sqrt(x)
        if self.mode == 11:
            return 1 / x
        return 1 / (1 + x * x)


def frequency(i: Int) -> Float64:
    var w = Float64(i + 1) / 16
    return -w if i % 2 else w


def finite[
    n: Int, w: Int
](f: Shape, adaptive: Bool) raises QuadratureError -> KronrodResult:
    var budget = 24577 if adaptive else n
    var b = Float64(-1) if f.i % 2 else Float64(1)
    comptime if w == 0:

        def scalar(x: Float64) {f} -> Float64:
            return f.evaluate[1](x)

        return gauss_kronrod[n](scalar, -b, b, max_evaluations=budget)
    else:
        return gauss_kronrod[n, w](f, -b, b, max_evaluations=budget)


def weighted[n: Int, w: Int](f: Shape) raises QuadratureError -> Float64:
    comptime if w == 0:

        def scalar(x: Float64) {f} -> Float64:
            return f.evaluate[1](x)

        return gauss_hermite[n](scalar)
    else:
        return gauss_hermite[n, w](f)


def whole[w: Int](f: Shape) raises QuadratureError -> QuadratureResult:
    comptime if w == 0:

        def scalar(x: Float64) {f} -> Float64:
            return f.evaluate[1](x)

        return sinh_sinh(scalar)
    else:
        return sinh_sinh[w](f)


def fourier[
    cosine: Bool, w: Int
](
    plan: OouraFourier[cosine], f: Shape
) raises QuadratureError -> QuadratureResult:
    var omega = frequency(f.i)
    comptime if w == 0:

        def scalar(x: Float64) {f} -> Float64:
            return f.evaluate[1](x)

        return plan.integrate(scalar, omega)
    else:
        return plan.integrate[w](f, omega)
