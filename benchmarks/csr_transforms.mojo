"""One-thread sparse scaling, extraction and transpose application."""

from std.benchmark import keep
from std.collections import ImmSpan
from std.os import abort
from datastructures import (
    CSRMatrix,
    SparseEntry,
    SparseVector,
    SparseVectorEntry,
    MatrixView,
    csr_diagonal,
    csr_scale_rows,
    csr_scale_columns,
    csr_transpose_matvec,
    csr_transpose_dense,
    csr_matvec,
    csr_dense,
)
from timing import header, measure


def _check(c: CSRMatrix, i: Int) -> Int:
    keep(c)
    var z = c.nnz()
    if not z:
        return 0
    var k = (i * 997) % z
    return z + c.column_indices()[k] + Int(c.values()[k] * 64)


def _observe(result: List[Float64], i: Int) -> Int:
    keep(result)
    return Int(result[(997 * i) % len(result)] * 64)


def _run(n: Int, d: Int, scattered: Bool) raises:
    comptime p = 17
    var tag = "spread-" if scattered else "local-"
    var data = List[SparseEntry](capacity=n * d)
    var weights = List[Float64](capacity=n + 1)
    weights.append(0)
    var pairs = List[SparseVectorEntry]()
    var rhs = List[Float64](capacity=n * p + 1)
    rhs.append(0)
    for i in range(n):
        var stride = n // d if scattered else 1
        var first = i % stride if scattered else min(i, n - d)
        for t in range(d):
            var value = Float64(1 + (5 * i + t) % 11) / 8
            data.append(SparseEntry(i, first + stride * t, value))
        var weight = Float64((13 * i + 7) % 17 - 8) / 4
        weights.append(weight)
        if i % 19 == 0:
            pairs.append(SparseVectorEntry(i, weight))
        for j in range(p):
            rhs.append(Float64((3 * i + 11 * j + 1) % 17 - 8) / 8)
    var a = CSRMatrix(n, n, data)
    var b = MatrixView(ImmSpan(rhs), n, p, offset=1)
    var dense = ImmSpan(weights)[1:]
    var sparse = SparseVector(n, pairs)
    var reps = max(1, 65536 // a.nnz())

    def build(i: Int) {imm data, n} -> Int:
        try:
            return _check(CSRMatrix(n, n, data), i)
        except:
            abort("assembly")

    def diagonal(i: Int) {imm a} -> Int:
        try:
            var x = csr_diagonal(a)
            keep(x)
            var k = i % x.nnz()
            return x.nnz() + x.indices()[k] + Int(x.values()[k] * 64)
        except:
            abort("diagonal")

    def transpose(i: Int) {imm a} -> Int:
        try:
            return _check(a.transpose(), i)
        except:
            abort("transpose")

    measure(String(tag, "build"), n, "scalar", reps, build)
    measure(String(tag, "diagonal"), n, "scalar", max(1, 32768 // n), diagonal)
    measure(String(tag, "transpose"), n, "scalar", reps, transpose)
    var transposed = a.transpose()

    def apply(i: Int) {imm transposed, imm dense} -> Int:
        try:
            return _observe(csr_matvec(transposed, dense), i)
        except:
            abort("matvec")

    measure(String(tag, "vector"), n, "cached", reps, apply)
    comptime for w in [1, 2, 4, 8, 16]:
        comptime for mode in range(4):

            def scaled(i: Int) {imm a, imm dense, imm sparse} -> Int:
                try:
                    comptime if mode == 0:
                        return _check(csr_scale_rows[w](a, dense), i)
                    elif mode == 1:
                        return _check(csr_scale_columns[w](a, dense), i)
                    elif mode == 2:
                        return _check(csr_scale_rows[w](a, sparse), i)
                    else:
                        return _check(csr_scale_columns[w](a, sparse), i)
                except:
                    abort("scale")

            comptime name = ["rows", "cols", "srows", "scols"][mode]
            measure(String(tag, name), n, String("w", w), reps, scaled)

        def vector(i: Int) {imm a, imm dense} -> Int:
            try:
                return _observe(csr_transpose_matvec[w](a, dense), i)
            except:
                abort("vector")

        def panel(i: Int) {imm a, imm b} -> Int:
            try:
                return _observe(csr_transpose_dense[w](a, b), i)
            except:
                abort("panel")

        def cached(i: Int) {imm transposed, imm b} -> Int:
            try:
                return _observe(csr_dense[w](transposed, b), i)
            except:
                abort("cached")

        measure(String(tag, "vector"), n, String("w", w), reps, vector)
        measure(
            String(tag, "panel"), n, String("w", w), max(1, reps // p), panel
        )
        measure(
            String(tag, "panel"),
            n,
            String("cached", w),
            max(1, reps // p),
            cached,
        )


def main() raises:
    header()
    for spread in [False, True]:
        _run(257, 7, spread)
        _run(2053, 33, spread)
