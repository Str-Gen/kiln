"""Price growing axes, steady updates and atomic batches separately."""

from std.benchmark import keep
from std.os import abort
from datastructures import (
    GrowingAxis,
    GrowingHistogram,
    GrowingIntegerAxis,
    GrowingRegularAxis,
    GrowingCategoryAxis,
)
from timing import header, measure


def _cases[
    A: GrowingAxis
](name: String, var axis: A, xs: List[A.Coordinate]) raises:
    comptime H = GrowingHistogram[A]
    var n = len(xs)
    var repetitions = 1 + 8192 // n
    if n == 257:

        def make(i: Int) {imm axis} -> Int:
            try:
                var h = H(axis.copy(), 257)
                keep(h)
                return len(h)
            except:
                abort("make")

        measure(String(name, "-build"), n, "scalar", 1024, make)

    var initial = H(axis^, 257)
    var full = initial.copy()
    _ = full.fill_all[1](xs)

    def point(i: Int) {mut full, imm xs} -> Int:
        try:
            for x in xs:
                _ = full.fill(x)
            keep(full)
            return Int(full.at(0))
        except:
            abort("point")

    measure(String(name, "-point"), n, "scalar", repetitions, point)
    var ready = initial.copy()
    _ = ready.fill_all[1](xs)
    comptime for w in [1, 4, 8, 16]:
        comptime if A != GrowingCategoryAxis[Int] or w == 1:
            var tag = String("w", w)

            def grow(i: Int) {imm initial, imm xs} -> Int:
                try:
                    var h = initial.copy()
                    _ = h.fill_all[w](xs)
                    keep(h)
                    return len(h) + Int(h.at(len(h) // 2))
                except:
                    abort("grow")

            def steady(i: Int) {imm ready, imm xs} -> Int:
                try:
                    var h = ready.copy()
                    _ = h.fill_all[w](xs)
                    keep(h)
                    return len(h) + Int(h.at(len(h) // 2))
                except:
                    abort("steady")

            measure(String(name, "-grow"), n, tag, repetitions, grow)
            measure(String(name, "-steady"), n, tag, repetitions, steady)


def main() raises:
    header()
    for n in [257, 4099, 65539]:
        var ints = List[Int](capacity=n)
        var values = List[Float64](capacity=n)
        var hot = List[Int](capacity=n)
        var state = UInt64(20261230)
        for i in range(n):
            state = state * 6364136223846793005 + 1442695040888963407
            var k = Int((state >> 32) % 257) - 128
            if i < 257:
                k = (i + 1) // 2 if i % 2 else -(i // 2)
            ints.append(k)
            values.append((Float64(k) + 0.5) / 4)
            hot.append(k if i % 32 == 0 else 0)
        _cases("integer", GrowingIntegerAxis(0, 1), ints)
        _cases("hot", GrowingIntegerAxis(0, 1), hot)
        _cases("regular", GrowingRegularAxis(0, 0.25, 1), values)
        var labels: List[Int] = [0]
        _cases("category", GrowingCategoryAxis[Int](labels), ints)
