"""Exact classifier identity and checked independent-cell addition."""

from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import (
    IntegerAxis,
    HistogramAxis,
    CategoryAxis,
    VariableAxis,
    FlowBins,
    MixedAxes,
    MixedHistogram,
    WeightedBins,
    HistogramError,
)


def test_counts_all_lanes() raises:
    for m in range(4):
        var lo = Bool(m & 1)
        var hi = Bool(m & 2)
        for n in range(1, 36):
            var axes = MixedAxes((IntegerAxis(0, n),))
            var f = FlowBins(lo, hi)
            var a = MixedHistogram(axes.copy(), [f])
            var b = MixedHistogram(axes^, [f])
            for i in range(-1, n + 1):
                _ = a.fill((i,), UInt64(i + 3))
                _ = b.fill((i,), UInt64(2 * (i + 3)))
            assert_true(a.compatible(b))
            comptime for w in [1, 2, 4, 8, 16]:
                var c = a.merged[w](b)
                var d = a.merged[w](a)
                for i in range(-Int(lo), n + Int(hi)):
                    assert_equal(c.at([i]), UInt64(3 * (i + 3)))
                    assert_equal(d.at([i]), UInt64(2 * (i + 3)))
                _ = c.fill((0,))
                assert_equal(a.at([0]), UInt64(3))
                assert_equal(b.at([0]), UInt64(6))


def test_incompatible_axes() raises:
    var h = MixedHistogram(MixedAxes((IntegerAxis(0, 4),)))
    var shifted = MixedHistogram(MixedAxes((IntegerAxis(1, 5),)))
    assert_false(h.compatible(shifted))
    with assert_raises(error=HistogramError.invalid_axis):
        _ = h.merged(shifted)
    var x = MixedHistogram(
        MixedAxes((VariableAxis([0, 2, 5]), CategoryAxis[String](["A", "B"])))
    )
    var edges = MixedHistogram(
        MixedAxes((VariableAxis([0, 3, 5]), CategoryAxis[String](["A", "B"])))
    )
    var labels = MixedHistogram(
        MixedAxes((VariableAxis([0, 2, 5]), CategoryAxis[String](["B", "A"])))
    )
    assert_true(x.compatible(x.copy()))
    assert_false(x.compatible(edges))
    assert_false(x.compatible(labels))
    var regular = MixedHistogram(MixedAxes((HistogramAxis(4, 0, 4),)))
    var other = MixedHistogram(MixedAxes((HistogramAxis(4, 0, 5),)))
    assert_false(regular.compatible(other))
    var flags = MixedAxes((IntegerAxis(0, 4),))
    var low = MixedHistogram(flags.copy(), [FlowBins(True, False)])
    var high = MixedHistogram(flags^, [FlowBins(False, True)])
    assert_equal(low.shape(), high.shape())
    assert_false(low.compatible(high))


def test_clipped_and_grouped_layout() raises:
    var h = MixedHistogram(MixedAxes((IntegerAxis(0, 10),)))
    _ = h.fill((4,))
    var (first, _) = h.slice[0](0, 5)
    var (last, _) = h.slice[0](5, 10)
    assert_false(first.compatible(last))
    assert_false(first.compatible(h.coarsen[0](2)))
    var (x, _) = h.rebin[0](6)
    var (y, _) = h.rebin[0](7)
    assert_equal(x.bin_range(0), y.bin_range(0))
    assert_equal(x.bins(), y.bins())
    assert_false(x.compatible(y))
    var (all, _) = h.slice[0](0, 10)
    assert_true(h.compatible(all))
    assert_equal(h.merged(all).at([4]), UInt64(2))
    var off = FlowBins(False, False)
    var empty = MixedHistogram(MixedAxes((CategoryAxis[Int]([]),)), [off])
    assert_equal(len(empty.merged(empty)), 0)


def test_overflow_every_position() raises:
    for k in range(19):
        var h = MixedHistogram(MixedAxes((IntegerAxis(0, 17),)))
        var g = h.copy()
        _ = h.fill((k - 1,), UInt64.max)
        _ = g.fill((k - 1,))
        comptime for w in [1, 2, 4, 8, 16]:
            with assert_raises(error=HistogramError.count_overflow):
                _ = h.merged[w](g)
            assert_equal(h.at([k - 1]), UInt64.max)
            assert_equal(g.at([k - 1]), UInt64(1))


def test_weighted_merge() raises:
    var a = MixedHistogram[IntegerAxis, P=WeightedBins](
        MixedAxes((IntegerAxis(0, 4),))
    )
    var b = a.copy()
    _ = a.fill((3,), 1.5)
    _ = b.fill((3,), -0.25)
    var c = a.merged[8](b)
    assert_equal(c.at([3]).sum_weights, 1.25)
    assert_equal(c.at([3]).sum_squares, 2.3125)
    _ = a.fill((0,), 1e154)
    with assert_raises(error=HistogramError.weight_overflow):
        _ = a.merged(a)
    assert_equal(a.at([0]).sum_weights, 1e154)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
