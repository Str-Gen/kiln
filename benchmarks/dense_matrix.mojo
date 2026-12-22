"""Separate checked view creation from full passes over existing views."""

from std.benchmark import keep, black_box
from std.testing import assert_equal
from std.time import perf_counter_ns
from datastructures import MatrixView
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


def main() raises:
    header()
    for n in [1, 7, 32, 129, 512]:
        _views(n)
