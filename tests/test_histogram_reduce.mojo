from std.math import nan, nextafter
from std.testing import TestSuite, assert_equal, assert_false, assert_raises
from datastructures import (
    BinWindow,
    ExcludedMass,
    Histogram,
    HistogramAxis,
    HistogramError,
    WeightedBins,
    reduce_histogram,
    project_histogram,
)


def test_every_source_cell() raises:
    var a = HistogramAxis(7, 0, 7)
    var b = HistogramAxis(5, 0, 5, underflow=False)
    var windows = [BinWindow(1, 6, 2), BinWindow(1, 5, 2)]
    comptime for w in [1, 2, 4, 8, 16]:
        for i in range(-1, 8):
            for j in range(6):
                var h = Histogram[2]([a, b])
                _ = h.fill([Float64(i), Float64(j)], 3)
                for left in [ExcludedMass.to_flows, ExcludedMass.discard]:
                    for right in [ExcludedMass.to_flows, ExcludedMass.discard]:
                        var result = reduce_histogram[w](
                            h, windows, [left, right]
                        )
                        var x = -1 if i < 1 else min(2, (i - 1) // 2)
                        var y = -1 if j < 1 else min(2, (j - 1) // 2)
                        var drop = (
                            y < 0
                            or (
                                (x < 0 or x == 2)
                                and left == ExcludedMass.discard
                            )
                            or (y == 2 and right == ExcludedMass.discard)
                        )
                        assert_equal(result.discarded, UInt64(3 if drop else 0))
                        assert_equal(result.bins.shape(), [4, 3])
                        for r in range(-1, 3):
                            for c in range(3):
                                assert_equal(
                                    result.bins.at([r, c]),
                                    UInt64(
                                        3 if not drop
                                        and r == x
                                        and c == y else 0
                                    ),
                                )


def test_composed_classification() raises:
    var h = Histogram[1]([HistogramAxis(13, 0, 13, overflow=False)])
    var first = reduce_histogram(h, [BinWindow(1, 13, 2)])
    var second = reduce_histogram(first.bins, [BinWindow(1, 6, 2)])
    for i in range(-1, 14):
        assert_equal(second.bins.fill([Float64(i)]), i < 11)
    assert_false(second.bins.fill([nan[.float64]()]))
    for k in range(-1, 2):
        assert_equal(second.bins.at([k]), 4)


def test_overflow_and_window_errors() raises:
    var h = Histogram[1]([HistogramAxis(3, 0, 3)])
    _ = h.fill([0], UInt64.max)
    _ = h.fill([1])
    var grouped = BinWindow(0, 2, 2)
    var discard = BinWindow(2, 3, 1)
    with assert_raises(error=HistogramError.count_overflow):
        _ = reduce_histogram(h, [grouped])
    with assert_raises(error=HistogramError.count_overflow):
        _ = reduce_histogram(h, [discard], ExcludedMass.discard)
    for bad in [BinWindow(0, 5, 1), BinWindow(2, 3, 2)]:
        with assert_raises(error=HistogramError.invalid_window):
            _ = reduce_histogram(h, [bad])
    assert_equal(h.at([0]), UInt64.max)


def test_weighted_rows_and_discarded_corners() raises:
    var a = HistogramAxis(4, 0, 4)
    var h = Histogram[2, WeightedBins]([a, a])
    _ = h.fill([-1, -1], -3)
    _ = h.fill([1, 1], 2)
    _ = h.fill([2, 2], -1)
    _ = h.fill([4, 4], 7)
    var window = BinWindow(1, 3, 2)
    var result = reduce_histogram[8](h, [window, window], ExcludedMass.discard)
    assert_equal(result.discarded.sum_weights, 4)
    assert_equal(result.discarded.sum_squares, 58)
    assert_equal(result.bins.at([0, 0]).sum_weights, 1)
    assert_equal(result.bins.at([0, 0]).sum_squares, 5)
    var projected = project_histogram(result.bins, [1])
    assert_equal(projected.at([0]).sum_weights, 1)
    _ = h.fill([1, 1], 1e154)
    _ = h.fill([2, 2], 1e154)
    with assert_raises(error=HistogramError.weight_overflow):
        _ = reduce_histogram[2](h, [window, window])
    assert_equal(h.at([1, 1]).sum_squares, 1e308)


def test_partial_groups_retain_input_classifier() raises:
    var a = HistogramAxis(31, -3.3, 1.9)
    var source = Histogram[1]([a])
    var r = reduce_histogram(source, [BinWindow(2, 30, 5)])
    var grouped = r.bins.axis(0)
    for i in range(32):
        var x = Float64(-3.3) + Float64(i) * 5.2 / 31
        for t in [nextafter(x, Float64(-5)), x, nextafter(x, Float64(5))]:
            var j = a.index(t)
            var k = -1 if j < 2 else min(5, (j - 2) // 5)
            assert_equal(grouped.index(t), k)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
