"""One-thread spline preparation, scalar queries and coordinate lanes."""

from std.benchmark import keep
from std.collections import Array, ImmSpan
from std.math import round
from datastructures import (
    BarycentricRational,
    UniformQuadraticSpline as Quadratic,
    UniformQuinticSpline as Quintic,
    VectorBarycentricRational as Curve,
    cardinal_b_spline_many,
)
from timing import header, measure


def _consume(x: Float64) -> Int:
    keep(x)
    return Int(round(x * 1024))


def _basis[d: Int](x: ImmSpan[Float64, _], label: StringSpan) raises:
    var n = len(x)
    var model = cardinal_b_spline_many[5, d, 1](x)
    comptime for w in [1, 2, 4, 8]:

        def evaluate(i: Int) {x, n} -> Int:
            try:
                var out = cardinal_b_spline_many[5, d, w](x)
                keep(out)
                return _consume(out[n // 2] + out[n - 1])
            except:
                return Int.min

        if cardinal_b_spline_many[5, d, w](x) != model:
            raise Error("spline basis width mismatch")
        measure(label, n, String(w), max(1, 32768 // n), evaluate)


def _uniform(y: ImmSpan[Float64, _]) raises:
    var n = len(y)
    var a = Quadratic(y, 0.25, -1.5)
    var b = Quintic(y, 0.25, -1.5)

    def construct2(i: Int) {y, n} -> Int:
        try:
            var s = Quadratic(y, 0.25, -1.5)
            keep(s)
            return n
        except:
            return 0

    def construct5(i: Int) {y, n} -> Int:
        try:
            var s = Quintic(y, 0.25, -1.5)
            keep(s)
            return n
        except:
            return 0

    def degree2(i: Int) {n, imm a} -> Int:
        try:
            var t = -1.5 + 0.25 * (Float64((37 * i) % (n - 1)) + 0.25)
            return _consume(a.value(t) + 0.25 * a.derivative(t))
        except:
            return Int.min

    def degree5(i: Int) {n, imm b} -> Int:
        try:
            var t = -1.5 + 0.25 * (Float64((37 * i) % (n - 1)) + 0.25)
            return _consume(
                b.value(t)
                + 0.25 * b.derivative(t)
                + 0.0625 * b.derivative[2](t)
            )
        except:
            return Int.min

    for i in range(n):
        var t = -1.5 + 0.25 * Float64(i)
        if a.value(t) != y[i] or b.value(t) != y[i]:
            raise Error("uniform spline knot mismatch")
    var reps = max(1, 8192 // n)
    measure("prepare2", n, "native", reps, construct2)
    measure("prepare5", n, "native", reps, construct5)
    measure("query2", n, "native", 8192, degree2)
    measure("query5", n, "native", 8192, degree5)


comptime _Point = Array[Float64, 3]


def _consume_point(p: _Point) -> Int:
    keep(p)
    return _consume(p[0] + p[1] + p[2])


def _vector(n: Int) raises:
    var x = List[Float64]()
    var y = List[_Point]()
    var columns = Array[List[Float64], 3](fill=List[Float64]())
    for i in range(n):
        x.append(Float64(i))
        var p = _Point(fill=0)
        for k in range(3):
            p[k] = Float64(((i + 19) * (k + 3) * 17) % 83 - 41) / 8
            columns[k].append(p[k])
        y.append(p^)
    var f = Curve[3](x, y, 3)
    var fa = BarycentricRational(x, columns[0], 3)
    var fb = BarycentricRational(x, columns[1], 3)
    var fc = BarycentricRational(x, columns[2], 3)

    def prepare(i: Int) {imm x, imm y} -> Int:
        try:
            var curve = Curve[3](x, y, 3)
            keep(curve)
            return len(curve)
        except:
            return 0

    def separate(i: Int) {n, imm fa, imm fb, imm fc} -> Int:
        try:
            var t = Float64(i % (n - 1)) + 0.25
            var point: _Point = [fa.value(t), fb.value(t), fc.value(t)]
            return _consume_point(point)
        except:
            return Int.min

    def scaled(i: Int) {n, imm f} -> Int:
        try:
            var t = Float64(i % (n - 1)) + 0.25
            return _consume_point(f._query[False, 1, True](t))
        except:
            return Int.min

    def scaled_tangent(i: Int) {n, imm f} -> Int:
        try:
            var t = Float64(i % (n - 1)) + 0.25
            return _consume_point(f._query[True, 1, True](t))
        except:
            return Int.min

    var reps = max(1, 16384 // n)
    measure("prepare3d", n, "native", max(1, 4096 // n), prepare)
    measure("point", n, "separate", reps, separate)
    measure("point", n, "scaled", reps, scaled)
    measure("tangent", n, "scaled", reps, scaled_tangent)
    comptime for w in [1, 2, 4, 8]:

        def point(i: Int) {n, imm f} -> Int:
            try:
                return _consume_point(f.value[w](Float64(i % (n - 1)) + 0.25))
            except:
                return Int.min

        def tangent(i: Int) {n, imm f} -> Int:
            try:
                return _consume_point(f.tangent[w](Float64(i % (n - 1)) + 0.25))
            except:
                return Int.min

        for i in range(min(n, 33)):
            if (
                point(i) != separate(i)
                or point(i) != scaled(i)
                or tangent(i) != scaled_tangent(i)
            ):
                raise Error("vector query mismatch")
        measure("point", n, String(w), reps, point)
        measure("tangent", n, String(w), reps, tangent)


def main() raises:
    header()
    for n in [9, 33, 257, 4097]:
        var x: List[Float64] = [0]
        var y: List[Float64] = [0]
        for i in range(n):
            x.append(Float64((37 * i) % 129 - 64) / 16)
            y.append(Float64((67 * i + 3 * i * i) % 89 - 44) / 16)
        _basis[0](x[1:], "basis")
        _basis[2](x[1:], "second")
        _uniform(y[1:])
        _vector(n)
