"""Scalar raster operations with checked padded views."""

from std.testing import assert_equal
from std.benchmark import keep
from std.time import perf_counter_ns
from datastructures import GrayView
from timing import header, report


def _pixels(n: Int) -> List[UInt8]:
    var data = List[UInt8](capacity=n)
    for i in range(n):
        data.append(UInt8((17 * i + 5) % 251))
    return data^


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


def _rows(n: Int, pad: Int, sign: Int, label: StringSpan) raises:
    var pitch = (n + 1 + pad) * sign
    var offset = 3 + (16 * (n + 1 + pad) if sign < 0 else 0)
    var data = _pixels(7 + 17 * (n + 1 + pad))
    var src = GrayView(Span(data), n + 1, 17, stride=pitch, offset=offset)

    def scan(v: Int) raises {src, n} -> Int:
        var part = src.window(v, 0, n, 17)
        var total = 0
        for row in part.rows():
            for value in row:
                total += Int(value)
        keep(total)
        return total

    for v in range(2):
        var expected = 0
        var window = src.window(v, 0, n, 17)
        for y in range(17):
            for x in range(n):
                var value = (17 * (offset + y * pitch + v + x) + 5) % 251
                assert_equal(window[x, y], UInt8(value))
                expected += value
        assert_equal(scan(v), expected)
    _measure(label, n, "scalar", max(2, min(8192, 1048576 // (17 * n))), scan)


def main() raises:
    header()
    for n in [1, 31, 257, 4097, 65539]:
        _rows(n, 0, 1, "rows-tight")
        _rows(n, 1, 1, "rows-one")
        _rows(n, 31, 1, "rows-pad")
        _rows(n, 257, -1, "rows-reverse")
