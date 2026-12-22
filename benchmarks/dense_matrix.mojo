"""Separate checked view creation from full passes over existing views."""

from std.benchmark import keep, black_box
from std.testing import assert_equal
from std.time import perf_counter_ns
from std.math import nan
from datastructures.dense_matrix import _validate_triangle
from datastructures.dense_matrix import _product_size, _check_result
from datastructures import triangular_solve, matmul, matmul_scalar, MatrixView
from timing import header, report


def _values(n: Int, pitch: Int, variant: Int) -> List[Int]:
    var data = List[Int](capacity=n * pitch)
    var state = UInt64(20261222 + 17 * variant)
    for _ in range(n * pitch):
        state = state * 6364136223846793005 + 1442695040888963407
        data.append(Int(state >> 48) - 32768)
    return data^


def _preflight(values: List[Int], rows: Int, cols: Int, pitch: Int) raises:
    var view = MatrixView(Span(values), rows, cols, row_stride=pitch)
    var transposed = view.transpose()
    var decimated = view.slice(
        0, 0, (rows + 1) // 2, (cols + 2) // 3, row_step=2, col_step=3
    )
    for i in range(rows):
        for j in range(cols):
            var x = values[i * pitch + j]
            assert_equal(view[i, j], x)
            assert_equal(transposed[j, i], x)
            if i % 2 == 0 and j % 3 == 0:
                assert_equal(decimated[i // 2, j // 3], x)


def _traverse(view: MatrixView[Int, _], n: Int, label: StringSpan) raises:
    var iterations = max(2, min(4096, 262144 // (view.rows() * view.cols())))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for _ in range(iterations):
            var a = black_box(view)
            var total = 0
            for i in range(a.rows()):
                for j in range(a.cols()):
                    total += a[i, j]
            keep(total)
            checksum += total
        var elapsed = perf_counter_ns() - start
        report(label, n, "scalar", sample, iterations, elapsed, checksum)


def _views(n: Int) raises:
    var m = n + 3
    var pitch = m + 1 + n % 8
    var values = _values(n, pitch, 0)
    var other = _values(n, pitch, 1)
    _preflight(values, n, m, pitch)
    _preflight(other, n, m, pitch)
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(16384):
            var data = Span(values) if i % 2 == 0 else Span(other)
            var v = MatrixView(
                black_box(data), n, m, row_stride=black_box(pitch)
            )
            keep(v)
            checksum += v[0, 0] + v[n - 1, m - 1]
        var elapsed = perf_counter_ns() - start
        report("view-build", n, "scalar", sample, 16384, elapsed, checksum)
    var a = MatrixView(Span(values), n, m, row_stride=pitch)
    _traverse(a, n, "view-rows")
    _traverse(a.transpose(), n, "view-transpose")
    _traverse(
        a.slice(0, 0, (n + 1) // 2, (m + 2) // 3, row_step=2, col_step=3),
        n,
        "view-decimated",
    )


def _gemm_data(rows: Int, pitch: Int, seed: Int) -> List[Float64]:
    var data = List[Float64](capacity=1 + rows * pitch)
    var state = UInt64(20261222 + 17 * seed)
    data.append(-3)
    for _ in range(rows * pitch):
        state = state * 6364136223846793005 + 1442695040888963407
        data.append(Float64(Int(state >> 58) - 32) / 8)
    return data^


def _gemm_shape(n: Int, mode: Int) -> Tuple[Int, Int, Int]:
    if mode == 1:
        return max(1, n // 3), n + 5, n + 7
    return n, n, n


def _check_gemm(a: MatrixView[Float64, _], b: MatrixView[Float64, _]) raises:
    var c = matmul_scalar(a, b)
    for i in range(a.rows()):
        for j in range(b.cols()):
            var v = 0
            for k in range(a.cols()):
                v += Int(a[i, k] * 8) * Int(b[k, j] * 8)
            assert_equal(c[i * b.cols() + j], Float64(v) / 64)
    comptime for width in [1, 2, 4, 8]:
        assert_equal(matmul[width](a, b), c)


def _gemm(n: Int, mode: Int, label: StringSpan) raises:
    var (m, k, p) = _gemm_shape(n, mode)
    var pitch = k + mode
    var right_pitch = p + mode
    var x = _gemm_data(m, pitch, 0)
    var y = _gemm_data(k, right_pitch, 1)
    var middle_x = len(x)
    var middle_y = len(y)
    x.extend(_gemm_data(m, pitch, 2))
    y.extend(_gemm_data(k, right_pitch, 3))
    var a = MatrixView(Span(x), m, k, row_stride=pitch, offset=1)
    var b = MatrixView(Span(y), k, p, row_stride=right_pitch, offset=1)
    var u = MatrixView(Span(x)[middle_x:], m, k, row_stride=pitch, offset=1)
    var v = MatrixView(
        Span(y)[middle_y:], k, p, row_stride=right_pitch, offset=1
    )
    if mode == 2:
        b = b.transpose()
        v = v.transpose()
    _check_gemm(a, b)
    _check_gemm(u, v)
    var times = max(2, min(1024, 262144 // (m * k * p)))
    # Measure just the finite scans against a previously checked output.
    var saved = matmul_scalar(a, b)
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(times):
            var left = black_box(a if i % 2 == 0 else u)
            var right = black_box(b if i % 2 == 0 else v)
            checksum += _product_size(left, right)
            _check_result(black_box(Span(saved)).as_imm())
        var elapsed = perf_counter_ns() - start
        report(label, n, "validation", sample, times, elapsed, checksum)
    comptime for width in [0, 1, 2, 4, 8]:
        comptime variant = "triple" if width == 0 else (
            "scalar" if width
            == 1 else ("v2" if width == 2 else ("v4" if width == 4 else "v8"))
        )
        for sample in range(-2, 7):
            var checksum = 0
            var start = perf_counter_ns()
            for i in range(times):
                var left = black_box(a if i % 2 == 0 else u)
                var right = black_box(b if i % 2 == 0 else v)
                var output: List[Float64]
                comptime if width == 0:
                    output = matmul_scalar(left, right)
                else:
                    output = matmul[width](left, right)
                keep(output)
                checksum += Int(
                    (
                        output[0]
                        + output[len(output) // 2]
                        + output[len(output) - 1]
                    )
                    * 64
                )
            var elapsed = perf_counter_ns() - start
            report(label, n, variant, sample, times, elapsed, checksum)


def _tri_data(n: Int, upper: Bool, unit: Bool) -> List[Float64]:
    var a = List[Float64](length=n * n, fill=nan[.float64]())
    var state = UInt64(20261222 + n)
    for i in range(n):
        for j in range(n):
            state = state * 6364136223846793005 + 1442695040888963407
            if (j > i and upper) or (j < i and not upper):
                a[i * n + j] = Float64(Int(state >> 60) - 8) / 8192
            elif i == j and not unit:
                a[i * n + j] = Float64(-2 if i % 2 else 4)
    return a^


def _tri_rhs(
    a: MatrixView[Float64, _], upper: Bool, unit: Bool, variant: Int
) raises -> Tuple[List[Float64], List[Float64]]:
    var x = List[Float64]()
    var result = List[Float64]()
    for i in range(a.rows()):
        x.append(Float64((17 * i + 5 + 3 * variant) % 29 - 14))
    for i in range(a.rows()):
        var total = Float64(0)
        for j in range(a.cols()):
            if (
                (j > i and upper)
                or (j < i and not upper)
                or (i == j and not unit)
            ):
                total += a[i, j] * x[j]
            elif i == j:
                total += x[i]
        result.append(total)
    return result^, x^


def _solve_triangle(n: Int, upper: Bool, unit: Bool, label: StringSpan) raises:
    var data = _tri_data(n, upper, unit)
    var a = MatrixView(Span(data), n, n)
    var (first, x) = _tri_rhs(a, upper, unit, 0)
    var (second, y) = _tri_rhs(a, upper, unit, 1)
    assert_equal(triangular_solve(a, first, upper=upper, unit_diagonal=unit), x)
    assert_equal(
        triangular_solve(a, second, upper=upper, unit_diagonal=unit), y
    )
    var times = max(2, min(4096, 524288 // (n * n)))
    comptime for validation in [False, True]:
        for sample in range(-2, 7):
            var checksum = 0
            var start = perf_counter_ns()
            for i in range(times):
                var rhs = black_box(Span(first) if i % 2 == 0 else Span(second))
                comptime if validation:
                    _validate_triangle(black_box(a), rhs.as_imm(), upper, unit)
                    checksum += n
                else:
                    var answer = triangular_solve(
                        black_box(a),
                        rhs.as_imm(),
                        upper=upper,
                        unit_diagonal=unit,
                    )
                    keep(answer)
                    checksum += Int(answer[0] + answer[n // 2] + answer[n - 1])
            var elapsed = perf_counter_ns() - start
            report(
                label,
                n,
                "validation" if validation else "scalar",
                sample,
                times,
                elapsed,
                checksum,
            )


def main() raises:
    header()
    for n in [1, 7, 32, 129, 512]:
        _views(n)
    for n in [3, 7, 17, 31, 32, 63, 64, 127, 192, 256]:
        _gemm(n, 0, "gemm-square")
        _gemm(n, 1, "gemm-wide")
        _gemm(n, 2, "gemm-transposed")
    for n in [1, 7, 32, 129, 512, 1025]:
        _solve_triangle(n, False, False, "tri-lower")
        _solve_triangle(n, True, False, "tri-upper")
        _solve_triangle(n, False, True, "tri-unit-lower")
        _solve_triangle(n, True, True, "tri-unit-upper")
