"""Time forward seeds, expressions, full matrices and grouped evaluation."""

from std.benchmark import keep, black_box
from std.collections import ImmSpan
from std.os import abort
from datastructures import (
    MixedJet,
    JetPoint,
    HessianFunction,
    DifferentiationError,
    hessian_batch,
)
from timing import header, measure


struct _Evaluate[smooth: Bool](HessianFunction):
    comptime dimension = 3

    @staticmethod
    def evaluate[
        w: Int
    ](p: JetPoint[3, w]) raises DifferentiationError -> MixedJet[3, w]:
        var x = p[0]
        var y = p[1]
        var z = p[2]
        comptime if Self.smooth:
            return (x * y).exp() + z.sin()
        else:
            return x * x * y + y * y * z + x * z + z * z * z


def _score(z: MixedJet[3]) -> Int:
    try:
        return (
            Int(z.value() * 128)
            + 3 * Int(z.first(0) * 128)
            + 11 * Int(z.second(1, 0) * 128)
        )
    except:
        abort("field")


def _basic() raises:
    comptime J = MixedJet[3]
    var x = J.variable(0.75, 0)
    var y = J.variable(1.25, 1)
    var z = J.variable(-0.5, 2)
    var f = x * x * y + y * y * z + x * z + z * z * z

    def seeds(i: Int) -> Int:
        try:
            var a = J.variable(black_box(Float64(i & 31) / 32), 0)
            var b = J.variable(1.25, 1)
            var c = J.variable(-0.5, 2)
            keep(a)
            keep(b)
            keep(c)
            return Int(128 * (a.value() + b.value() + c.value()))
        except:
            abort("seeds")

    def product(i: Int) {imm x, imm y} -> Int:
        try:
            var v = black_box(x) * y
            keep(v)
            return _score(v)
        except:
            abort("product")

    def quotient(i: Int) {imm x, imm y} -> Int:
        try:
            var v = black_box(x) / y
            keep(v)
            return _score(v)
        except:
            abort("quotient")

    def composition(i: Int) {imm f} -> Int:
        try:
            var v = black_box(f).exp()
            keep(v)
            return _score(v)
        except:
            abort("composition")

    def matrix(i: Int) {imm f} -> Int:
        var h = black_box(f).hessian()
        keep(h)
        return Int(128 * (h[0][1] + 3 * h[1][2] + 11 * h[2][2]))

    measure("seeds", 3, "kiln", 8192, seeds)
    measure("product", 3, "kiln", 4096, product)
    measure("quotient", 3, "kiln", 4096, quotient)
    measure("exp", 3, "kiln", 4096, composition)
    measure("matrix", 3, "kiln", 8192, matrix)


def _batch[smooth: Bool](points: ImmSpan[Float64, _], work: StringSpan):
    var n = len(points) // 3
    comptime for w in [1, 2, 4, 8]:

        def one(i: Int) {imm points} -> Int:
            try:
                var result = hessian_batch[_Evaluate[smooth], w](
                    black_box(points)
                )
                keep(result)
                var m = len(result)
                return (
                    m
                    + _score(result[0])
                    + 3 * _score(result[m // 2])
                    + 11 * _score(result[m - 1])
                )
            except:
                abort("batch")

        measure(work, n, String("w", w), max(2, 2048 // n), one)


def main() raises:
    header()
    _basic()
    for n in [1, 7, 33, 1027, 4099]:
        var input = List[Float64](capacity=1 + 3 * n)
        var u = UInt64(20261230)
        for _ in range(1 + 3 * n):
            u = u * 6364136223846793005 + 1442695040888963407
            input.append(Float64(Int(u >> 55) - 256) / 128)
        var points = ImmSpan(input)[1:]
        _batch[False](points, "cubic")
        _batch[True](points, "smooth")
