"""Direct factor reuse versus factorization per solve."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep
from std.time import perf_counter_ns
from datastructures import (
    tridiagonal_solve,
    QRFactorization,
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


def _tall(n: Int) -> List[Float64]:
    var a = List[Float64]()
    for i in range(2 * n):
        for j in range(n):
            var t = Float64((17 * i + 31 * j + i * j) % 23 - 11) / 128
            a.append(t + 2 if i == j else t)
    return a^


def _score(x: List[Float64]) -> Int:
    keep(x)
    return Int(1000 * (x[0] + x[len(x) - 1])) + len(x)


def _qr(n: Int) raises:
    var a = _tall(n)
    var rhs = List[Float64](length=2 * n, fill=1)
    var qr = QRFactorization(MatrixView(Span(a), 2 * n, n))
    for value in qr.apply_q(qr.apply_qt(rhs)):
        assert_true(abs(value - 1) < 1e-12)

    def reuse() raises {qr, rhs} -> Int:
        keep(rhs)
        return _score(qr.apply_qt(rhs))

    def rebuild() raises {a, rhs, n} -> Int:
        keep(a)
        keep(rhs)
        var f = QRFactorization(MatrixView(Span(a), 2 * n, n))
        return _score(f.apply_qt(rhs))

    _measure(n, "qr-apply", reuse, rebuild)


def _least_squares(n: Int) raises:
    var a = _tall(n)
    var rhs = List[Float64](length=2 * n, fill=0)
    for i in range(2 * n):
        for j in range(n):
            rhs[i] += a[i * n + j]
    var qr = QRFactorization(MatrixView(Span(a), 2 * n, n))
    for value in qr.least_squares(rhs):
        assert_true(abs(value - 1) < 1e-12)

    def reuse() raises {qr, rhs} -> Int:
        keep(rhs)
        return _score(qr.least_squares(rhs))

    def rebuild() raises {a, rhs, n} -> Int:
        keep(a)
        keep(rhs)
        var f = QRFactorization(MatrixView(Span(a), 2 * n, n))
        return _score(f.least_squares(rhs))

    _measure(n, "least-squares", reuse, rebuild)


def _tri(n: Int) raises:
    var e = List[Float64](length=n - 1, fill=-1)
    var d = List[Float64](length=n, fill=4)
    var rhs = List[Float64](length=n, fill=2)
    rhs[0] += 1
    rhs[n - 1] += 1
    for v in tridiagonal_solve(e, d, e, rhs):
        assert_true(abs(v - 1) < 1e-14)
    var turns = max(2, min(4096, 65536 // n))
    for sample in range(-2, 7):
        var check = 0
        var start = perf_counter_ns()
        for _ in range(turns):
            keep(rhs)
            var x = tridiagonal_solve(e, d, e, rhs)
            keep(x)
            check += Int(100 * (x[0] + x[n - 1]) + 0.5)
        report(
            "tridiagonal",
            n,
            "scalar",
            sample,
            turns,
            perf_counter_ns() - start,
            check,
        )


def main() raises:
    header()
    for n in [1, 4, 16, 64, 128]:
        _cholesky(n)
        if n <= 64:
            _qr(n)
            _least_squares(n)
    for n in [1, 17, 257, 4097, 65539]:
        _tri(n)
