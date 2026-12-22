"""Direct factor reuse versus factorization per solve."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep
from std.time import perf_counter_ns
from datastructures import (
    CholeskyFactorization,
    MatrixView,
)
from timing import header, report


def _measure(
    n: Int,
    label: StringSpan,
    a: Some[def() raises -> Int],
    b: Some[def() raises -> Int],
) raises:
    assert_equal(a(), b())
    var turns = max(2, min(4096, 32768 // (n * n)))
    for mode in range(2):
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            if mode:
                for _ in range(turns):
                    check += b()
            else:
                for _ in range(turns):
                    check += a()
            var elapsed = perf_counter_ns() - start
            if mode:
                report(label, n, "rebuild", sample, turns, elapsed, check)
            else:
                report(label, n, "scalar", sample, turns, elapsed, check)


def _spd(n: Int) -> List[Float64]:
    var a = List[Float64](length=n * n, fill=0)
    for i in range(n):
        a[i * n + i] = 4
        if i:
            a[i * n + i] += 0.0625
            a[i * n + i - 1] = 0.5
            a[(i - 1) * n + i] = 0.5
    return a^


def _cholesky(n: Int) raises:
    var a = _spd(n)
    var rhs = List[Float64](length=n, fill=0)
    for i in range(n):
        for j in range(n):
            rhs[i] += a[i * n + j]
    var factor = CholeskyFactorization(MatrixView(Span(a), n, n))
    for value in factor.solve(rhs):
        assert_equal(value, Float64(1))

    def reuse() raises {factor, rhs, n} -> Int:
        keep(rhs)
        var x = factor.solve(rhs)
        keep(x)
        return Int(x[0] + x[n - 1]) + n

    def rebuild() raises {a, rhs, n} -> Int:
        keep(a)
        keep(rhs)
        var f = CholeskyFactorization(MatrixView(Span(a), n, n))
        var x = f.solve(rhs)
        keep(x)
        return Int(x[0] + x[n - 1]) + n

    _measure(n, "cholesky-solve", reuse, rebuild)


def main() raises:
    header()
    for n in [1, 4, 16, 64, 128]:
        _cholesky(n)
