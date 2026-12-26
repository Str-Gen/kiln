from std.collections import Array
from std.testing import TestSuite, assert_equal, assert_raises

from datastructures import (
    Histogram,
    HistogramAxis,
    HistogramError,
    WeightedBins,
    project_histogram,
)


def test_every_order() raises:
    var a = HistogramAxis(2, 0, 2)
    var b = HistogramAxis(1, 0, 1, underflow=False)
    var h = Histogram[3]([a, b, a])
    for i in range(-1, 3):
        for j in range(2):
            for k in range(-1, 3):
                _ = h.fill(
                    [Float64(i), Float64(j), Float64(k)],
                    UInt64(100 * (i + 1) + 10 * j + k + 1),
                )
    comptime for w in [1, 2, 4, 8, 16]:
        for u in range(3):
            for v in range(3):
                if u == v:
                    continue
                var axes: Array[Int, 2] = [u, v]
                var dst = project_histogram[w](h, axes)
                var total = UInt64(0)
                for x in range(-Int(u != 1), 3 - Int(u == 1)):
                    for y in range(-Int(v != 1), 3 - Int(v == 1)):
                        var count = UInt64(0)
                        for i in range(-1, 3):
                            for j in range(2):
                                for k in range(-1, 3):
                                    var p = [i, j, k]
                                    if p[u] == x and p[v] == y:
                                        count += h.at(p)
                        assert_equal(dst.at([x, y]), count)
                        total += count
                assert_equal(total, 5008)
    var copy = project_histogram(h, [2, 0, 1])
    _ = copy.fill([1, 0, 0])
    assert_equal(copy.at([1, 0, 0]), h.at([0, 0, 1]) + 1)


def test_projection_failures() raises:
    var a = HistogramAxis(2, 0, 2)
    var h = Histogram[2]([a, a])
    for bad in [[1, 1], [0, 2], [-1, 0]]:
        with assert_raises(error=HistogramError.invalid_projection):
            _ = project_histogram(h, bad)
    _ = h.fill([0, 0], UInt64.max)
    _ = h.fill([0, 1])
    with assert_raises(error=HistogramError.count_overflow):
        _ = project_histogram[8](h, [0])
    assert_equal(h.at([0, 0]), UInt64.max)


def test_weighted_merge() raises:
    var a = HistogramAxis(3, 0, 3)
    var h = Histogram[2, WeightedBins]([a, a])
    _ = h.fill([1, 0], 1e16)
    _ = h.fill([1, 0], 1)
    _ = h.fill([1, 1], -1e16)
    var line = project_histogram[4](h, [0])
    assert_equal(line.at([1]).sum_weights, 1)
    assert_equal(line.at([1]).sum_squares, 2e32)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
