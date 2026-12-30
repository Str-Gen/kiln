"""Measure exact fixed matrix reads and arithmetic on repeatable input pools."""

from std.benchmark import black_box, keep
from std.collections import Array
from std.os import abort
from datastructures import (
    StaticMatrixView,
    exact_determinant,
    exact_minor,
    exact_cofactor,
    exact_cofactors,
    exact_adjugate_and_determinant,
    exact_inverse,
)
from timing import header, measure


def _pool[n: Int, wide: Bool = False]() -> List[Array[Int64, n * n]]:
    var outp = List[Array[Int64, n * n]](capacity=32)
    var u = UInt64(20261230)
    for _ in range(32):
        var a = Array[Int64, n * n](fill=0)
        for k in range(n * n):
            u = u * 6364136223846793005 + 1442695040888963407
            comptime if wide:
                a[k] = Int64(u)
            else:
                a[k] = Int64((u >> 32) % 5) - 2 + 24 * Int64(k // n == k % n)
        outp.append(a^)
    return outp^


def _run[n: Int]():
    var small = _pool[n]()
    var large = _pool[n, True]()
    var repeated = small.copy()
    for i in range(len(repeated)):
        for j in range(n):
            repeated[i][(n - 1) * n + j] = repeated[i][j]

    def read(i: Int) {imm small} -> Int:
        ref a = small[black_box(i & 31)]
        var v = StaticMatrixView[n, n](a)
        keep(v)
        return Int(a[0])

    def det(i: Int) {imm small} -> Int:
        try:
            var x = exact_determinant(
                StaticMatrixView[n, n](small[black_box(i & 31)])
            )
            keep(x)
            return x.to_int()
        except:
            abort("determinant")

    def minor(i: Int) {imm small} -> Int:
        try:
            var x = exact_minor(
                StaticMatrixView[n, n](small[black_box(i & 31)]),
                i % n,
                (i + 1) % n,
            )
            keep(x)
            return x.to_int()
        except:
            abort("minor")

    def cofactor(i: Int) {imm small} -> Int:
        try:
            var x = exact_cofactor(
                StaticMatrixView[n, n](small[black_box(i & 31)]),
                i % n,
                (i + 1) % n,
            )
            keep(x)
            return x.to_int()
        except:
            abort("cofactor")

    def table(i: Int) {imm small} -> Int:
        try:
            var x = exact_cofactors(
                StaticMatrixView[n, n](small[black_box(i & 31)])
            )
            keep(x)
            return (
                x[0][0].to_int()
                + 3 * x[0][n - 1].to_int()
                + 11 * x[n - 1][0].to_int()
            )
        except:
            abort("cofactors")

    def pair(i: Int) {imm small} -> Int:
        try:
            var x, d = exact_adjugate_and_determinant(
                StaticMatrixView[n, n](small[black_box(i & 31)])
            )
            keep(x)
            keep(d)
            return (
                d.to_int()
                + 3 * x[0][n - 1].to_int()
                + 11 * x[n - 1][0].to_int()
            )
        except:
            abort("adjugate")

    def inverse(i: Int) {imm small} -> Int:
        try:
            var x = exact_inverse(
                StaticMatrixView[n, n](small[black_box(i & 31)])
            )
            keep(x)
            return (
                x[0][n - 1].numerator().to_int()
                + 3 * x[n - 1][0].denominator().to_int()
            )
        except:
            abort("inverse")

    def singular(i: Int) {imm repeated} -> Int:
        try:
            var x = exact_inverse(
                StaticMatrixView[n, n](repeated[black_box(i & 31)])
            )
            keep(x)
            abort("missing singularity")
        except err:
            keep(err)
            return 1

    def wide(i: Int) {imm large} -> Int:
        try:
            var x = exact_determinant(
                StaticMatrixView[n, n](large[black_box(i & 31)])
            )
            keep(x)
            return x.bit_length() + x.sign()
        except:
            abort("large determinant")

    var reps = max(8, 8192 // (n * (1 << n)))
    measure("view", n, "kiln", 8192, read)
    measure("det", n, "kiln", reps, det)
    measure("minor", n, "kiln", reps, minor)
    measure("cofactor", n, "kiln", reps, cofactor)
    measure("table", n, "kiln", reps, table)
    measure("pair", n, "kiln", reps, pair)
    measure("inverse", n, "kiln", max(4, reps // 4), inverse)
    measure("singular", n, "kiln", max(4, reps // 4), singular)
    measure("wide", n, "kiln", reps, wide)


def main():
    header()
    comptime for n in [2, 3, 4, 6, 8]:
        _run[n]()
