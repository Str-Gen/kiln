"""Sparse fixture construction, products and end-to-end checked solves."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep
from std.math import round, sqrt
from std.time import perf_counter_ns
from datastructures import (
    power_iteration,
    PowerEvidence,
    JacobiPreconditioner,
    gmres,
    CSRMatrix,
    SparseEntry,
    IterationStatus,
    IterationResult,
    csr_matvec,
    conjugate_gradient,
)
from timing import header, report


def _tridiagonal(n: Int, lower: Float64, upper: Float64) -> List[SparseEntry]:
    var a = List[SparseEntry]()
    for i in range(n):
        if i:
            a.append(SparseEntry(i, i - 1, lower))
        a.append(SparseEntry(i, i, 4))
        if i + 1 < n:
            a.append(SparseEntry(i, i + 1, upper))
    return a^


def _vectors(n: Int) -> List[List[Float64]]:
    var inputs = List[List[Float64]]()
    for v in range(2):
        var x = List[Float64]()
        for i in range(n):
            x.append(Float64((17 * i + 5 * v) % 13 - 6))
        inputs.append(x^)
    return inputs^


def _rhs(
    n: Int, x: List[Float64], lower: Float64, upper: Float64
) -> List[Float64]:
    var b = List[Float64]()
    for i in range(n):
        var total = 4 * x[i]
        if i:
            total += lower * x[i - 1]
        if i + 1 < n:
            total += upper * x[i + 1]
        b.append(total)
    return b^


def _measure(
    label: StringSpan,
    n: Int,
    variant: StringSpan,
    turns: Int,
    operation: Some[def(Int) raises -> Int],
) raises:
    for sample in range(-2, 7):
        var check = 0
        var start = perf_counter_ns()
        for i in range(turns):
            check += operation(i % 2)
        report(
            label, n, variant, sample, turns, perf_counter_ns() - start, check
        )


def _score(result: IterationResult) -> Int:
    keep(result)
    return 1024 * result.iterations() + Int(
        round(
            32
            * (result.solution[0] + result.solution[len(result.solution) - 1])
        )
    )


def _cg(n: Int) raises:
    var entries = _tridiagonal(n, -1, -1)
    var a = CSRMatrix(n, n, entries)
    assert_equal(a.nnz(), 3 * n - 2)
    var xs = _vectors(n)
    var bs = List[List[Float64]]()
    var g = List[Float64](length=n, fill=0)
    for v in range(2):
        bs.append(_rhs(n, xs[v], -1, -1))
        assert_equal(csr_matvec(a, xs[v]), bs[v])
        var solved = conjugate_gradient(
            a, bs[v], g, max_iterations=64, relative_tolerance=1e-10
        )
        assert_equal(solved.status, IterationStatus.converged)
        for i in range(n):
            assert_true(abs(solved.solution[i] - xs[v][i]) < 1e-7)
        var exact = conjugate_gradient(
            a, bs[v], xs[v], max_iterations=64, relative_tolerance=1e-10
        )
        assert_equal(exact.iterations(), 0)
        assert_equal(exact.status, IterationStatus.converged)
        assert_equal(exact.solution, xs[v])

    def build_csr(v: Int) raises {entries, n} -> Int:
        keep(entries)
        var result = CSRMatrix(n, n, entries)
        keep(result)
        return result.nnz()

    def product(v: Int) raises {a, xs} -> Int:
        var y = csr_matvec(a, xs[v])
        keep(y)
        return Int(y[0] + y[len(y) - 1])

    def solve(v: Int) raises {a, bs, g} -> Int:
        return _score(
            conjugate_gradient(
                a, bs[v], g, max_iterations=64, relative_tolerance=1e-10
            )
        )

    def initial(v: Int) raises {a, bs, xs} -> Int:
        return _score(
            conjugate_gradient(
                a, bs[v], xs[v], max_iterations=64, relative_tolerance=1e-10
            )
        )

    _measure("csr-build", n, "scalar", max(2, min(4096, 65536 // n)), build_csr)
    _measure(
        "csr-product", n, "scalar", max(2, min(8192, 262144 // n)), product
    )
    _measure("cg", n, "scalar", max(2, min(2048, 32768 // n)), solve)
    _measure("cg", n, "exact", max(2, min(4096, 65536 // n)), initial)


def _gmres(n: Int, restart: Int, variant: StringSpan) raises:
    var entries = _tridiagonal(n, 1, -0.5)
    var a = CSRMatrix(n, n, entries)
    var xs = _vectors(n)
    var bs = List[List[Float64]]()
    var g = List[Float64](length=n, fill=0)
    for v in range(2):
        bs.append(_rhs(n, xs[v], 1, -0.5))
        assert_equal(csr_matvec(a, xs[v]), bs[v])
        var checked = gmres(
            a,
            bs[v],
            g,
            restart=restart,
            max_iterations=64,
            relative_tolerance=1e-10,
        )
        assert_equal(checked.status, IterationStatus.converged)
        for i in range(n):
            assert_true(abs(checked.solution[i] - xs[v][i]) < 1e-7)

    def solve(v: Int) raises {a, bs, g, restart} -> Int:
        return _score(
            gmres(
                a,
                bs[v],
                g,
                restart=restart,
                max_iterations=64,
                relative_tolerance=1e-10,
            )
        )

    _measure("gmres", n, variant, max(2, min(1024, 8192 // n)), solve)


def _jacobi(n: Int) raises:
    var entries = List[SparseEntry]()
    var xs = _vectors(n)
    var bs = xs.copy()
    var g = List[Float64](length=n, fill=0)
    for i in range(n):
        var d = Float64(1 << (4 * (i % 4)))
        entries.append(SparseEntry(i, i, d))
        for v in range(2):
            bs[v][i] *= d
    var a = CSRMatrix(n, n, entries)
    var pre = JacobiPreconditioner(a)
    for v in range(2):
        assert_equal(pre.apply(bs[v]), xs[v])
        for enabled in [False, True]:
            var scaling = pre.copy() if enabled else JacobiPreconditioner()
            var cg = conjugate_gradient(
                a,
                bs[v],
                g,
                max_iterations=64,
                relative_tolerance=1e-12,
                preconditioner=scaling,
            )
            var gm = gmres(
                a,
                bs[v],
                g,
                restart=4,
                max_iterations=64,
                relative_tolerance=1e-12,
                preconditioner=scaling,
            )
            assert_equal(cg.status, IterationStatus.converged)
            assert_equal(gm.status, IterationStatus.converged)
            for i in range(n):
                assert_true(abs(cg.solution[i] - xs[v][i]) < 1e-5)
                assert_true(abs(gm.solution[i] - xs[v][i]) < 1e-5)

    def construct(v: Int) raises {a} -> Int:
        keep(a)
        var pc = JacobiPreconditioner(a)
        keep(pc)
        return a.rows()

    def scale(v: Int) raises {bs, pre} -> Int:
        var y = pre.apply(bs[v])
        keep(y)
        return Int(y[0] + y[len(y) - 1])

    def cg_plain(v: Int) raises {a, bs, g} -> Int:
        return _score(
            conjugate_gradient(
                a, bs[v], g, max_iterations=64, relative_tolerance=1e-12
            )
        )

    def cg_pre(v: Int) raises {a, bs, g, pre} -> Int:
        return _score(
            conjugate_gradient(
                a,
                bs[v],
                g,
                max_iterations=64,
                relative_tolerance=1e-12,
                preconditioner=pre,
            )
        )

    def gm_plain(v: Int) raises {a, bs, g} -> Int:
        return _score(
            gmres(
                a,
                bs[v],
                g,
                restart=4,
                max_iterations=64,
                relative_tolerance=1e-12,
            )
        )

    def gm_pre(v: Int) raises {a, bs, g, pre} -> Int:
        return _score(
            gmres(
                a,
                bs[v],
                g,
                restart=4,
                max_iterations=64,
                relative_tolerance=1e-12,
                preconditioner=pre,
            )
        )

    var turns = max(2, min(1024, 32768 // n))
    _measure("jacobi", n, "construct", 8 * turns, construct)
    _measure("jacobi", n, "apply", 8 * turns, scale)
    _measure("jacobi-cg", n, "plain", turns, cg_plain)
    _measure("jacobi-cg", n, "scaled", turns, cg_pre)
    _measure("jacobi-gmres", n, "plain", turns, gm_plain)
    _measure("jacobi-gmres", n, "scaled", turns, gm_pre)


def _power(n: Int, top: Float64, other: Float64, variant: StringSpan) raises:
    var entries = List[SparseEntry]()
    var starts = List[List[Float64]]()
    for i in range(n):
        entries.append(SparseEntry(i, i, top if i == 0 else other))
    for v in range(2):
        var x = List[Float64](capacity=n)
        for i in range(n):
            x.append(-1.0 if (17 * i + 5 * v) % 7 < 3 else 1.0)
        starts.append(x^)
    var a = CSRMatrix(n, n, entries)
    for v in range(2):
        var est = power_iteration(
            a, starts[v], max_iterations=48, relative_tolerance=1e-9
        )
        if n > 1 and top == -other:
            assert_equal(est.status, IterationStatus.ambiguous)
            assert_equal(est.evidence, PowerEvidence.tied_diagonal)
            assert_equal(est.iterations(), 2)
        elif n > 1 and other > 0.99:
            assert_equal(est.status, IterationStatus.iteration_limit)
            assert_equal(est.iterations(), 48)
        else:
            assert_equal(est.status, IterationStatus.converged)
            assert_equal(est.evidence, PowerEvidence.unique_diagonal)
        # Exact two-eigenspace model. The relative coordinate scale at
        # step k is (other/top)^k, independent of normalization.
        var ratio = Float64(1)
        var norm = Float64(1)
        for k in range(est.iterations() + 1):
            var tail = Float64(n - 1) * ratio * ratio
            norm = sqrt(1 + tail)
            var q = (top + other * tail) / (1 + tail)
            var residual = abs(top - other) * sqrt(tail) / (1 + tail)
            assert_true(abs(est.residuals[k] - residual) < 1e-9)
            if k == est.iterations():
                assert_true(abs(q - est.eigenvalue) < 1e-9)
                break
            ratio *= other / top
        var sign = Float64(-1 if top < 0 and est.iterations() % 2 == 1 else 1)
        for j in range(n):
            var expected = (
                sign * starts[v][j] * (1.0 if j == 0 else ratio) / norm
            )
            assert_true(abs(est.vector[j] - expected) < 1e-11)

    def estimate(v: Int) raises {a, starts} -> Int:
        var eig = power_iteration(
            a, starts[v], max_iterations=48, relative_tolerance=1e-9
        )
        keep(eig)
        return (
            4096 * eig.iterations()
            + Int(round(1024 * eig.eigenvalue))
            + Int(eig.vector[0] > 0)
        )

    _measure("power", n, variant, max(2, min(512, 16384 // n)), estimate)


def main() raises:
    header()
    for n in [1, 17, 257, 4097, 65539]:
        _cg(n)
        _gmres(n, 1, "restart1")
        _gmres(n, 4, "restart4")
        _gmres(n, 16, "restart16")
        _jacobi(n)
        _power(n, 1, 0.5, "gap")
        _power(n, -1, 0.5, "negative")
        _power(n, 1, 1023.0 / 1024, "slow")
        _power(n, -1, 1, "tied")
