"""Measure dense endpoint policies and repeated scalar or SIMD point counts."""
from std.benchmark import keep
from std.collections import ImmSpan
from std.collections.interval import Interval
from std.testing import assert_equal
from datastructures import ContinuousInterval, IntervalBounds, IntervalPredicate
from value_timing import header, measure

comptime Window = ContinuousInterval[Float64]


def _bounds(i: Int) -> IntervalBounds:
    if i == 0:
        return IntervalBounds.open
    if i == 1:
        return IntervalBounds.right_open
    if i == 2:
        return IntervalBounds.left_open
    return IntervalBounds.closed


def _digest(x: Window) -> UInt64:
    if x.is_empty():
        return 0
    return UInt64(
        1
        + 8 * Int(x.lower())
        + 2048 * Int(x.upper())
        + Int(x.bounds().includes_lower())
        + 2 * Int(x.bounds().includes_upper())
    )


def _queries[
    w: Int
](
    points: ImmSpan[Float64, _],
    p: IntervalPredicate[.float64],
    mode: Int,
    expected: Int,
) raises:
    def scan() raises {p, points} -> UInt64:
        keep(points)
        return UInt64(p.count[w](points))

    assert_equal(scan(), UInt64(expected))
    for sample in range(-2, 7):
        measure(mode, len(points), w, sample, scan)


def _windows(n: Int) -> List[Window]:
    var out = List[Window](capacity=n)
    for i in range(n):
        var a = (i * 17 + 3) % 97
        out.append(
            Window(Float64(a), Float64(a + (i * 13 + 19) % 49), _bounds(i % 4))
        )
    return out^


def _pairs(n: Int) raises:
    var lhs = _windows(n)
    var rhs = List[Window](capacity=n)
    for i in range(n):
        var b = (i * 11 + 23) % 97
        rhs.append(
            Window(Float64(b), Float64(b + (i * 7) % 43), _bounds(i // 4 % 4))
        )

    def build() raises {n} -> UInt64:
        var windows = _windows(n)
        keep(windows)
        return UInt64(n) + _digest(windows[n // 2])

    def overlap() raises {lhs, rhs, n} -> UInt64:
        var total = UInt64(0)
        for i in range(n):
            total += UInt64(lhs[i].overlaps(rhs[i]))
        return total

    def common() raises {lhs, rhs, n} -> UInt64:
        var total = UInt64(0)
        for i in range(n):
            total += _digest(lhs[i].intersection(rhs[i]))
        return total

    def subtract() raises {lhs, rhs, n} -> UInt64:
        var total = UInt64(0)
        for i in range(n):
            var parts = lhs[i].difference(rhs[i])
            for part in parts:
                total += _digest(part)
        return total

    for sample in range(-2, 7):
        measure(4, n, 1, sample, build)
        measure(5, n, 1, sample, overlap)
        measure(6, n, 1, sample, common)
        measure(7, n, 1, sample, subtract)


def main() raises:
    header()
    for n in [7, 65, 257, 4099, 65539, 1048583]:
        var data = List[Float64](capacity=n + 1)
        for i in range(n + 1):
            data.append(Float64((i * 37 + 11) % 113))
        var points = ImmSpan(data)[1:]
        var standard = Interval(Float64(31), Float64(83))

        def pinned() raises {points, standard} -> UInt64:
            keep(points)
            var total = UInt64(0)
            for x in points:
                total += UInt64(x in standard)
            return total

        for sample in range(-2, 7):
            measure(1, n, -1, sample, pinned)
        for mode in range(4):
            var x = Window(31, 83, _bounds(mode))
            var expected = 0
            for point in points:
                expected += Int(x.contains(point))
            if mode == 1:
                assert_equal(pinned(), UInt64(expected))
            var p = IntervalPredicate(x)
            comptime for w in [1, 2, 4, 8, 16]:
                _queries[w](points, p, mode, expected)
        if n <= 65539:
            _pairs(n)
