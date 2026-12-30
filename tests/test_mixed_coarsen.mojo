"""Exact grouping of typed bins, windows and consecutive reductions."""

from std.collections import Counter
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    IntegerAxis,
    HistogramAxis,
    VariableAxis,
    CategoryAxis,
    FlowBins,
    HistogramError,
    MixedAxes,
    MixedHistogram,
    WeightedBins,
)


def test_tuple_counts_and_width_tails() raises:
    for m in range(4):
        var lo = Bool(m & 1)
        var hi = Bool(m & 2)
        for n in [1, 2, 3, 7, 8, 11, 15, 16, 17, 31, 32, 33]:
            var h = MixedHistogram(
                MixedAxes((HistogramAxis(12, 0, 12), IntegerAxis(0, n))),
                [FlowBins(lo, hi), FlowBins(False, False)],
            )
            for i in range(-1, 13):
                for j in range(n):
                    _ = h.fill((Float64(i), j), UInt64(1 + (i + 1) * n + j))
            for g in [1, 2, 3, 4, 6, 12]:
                var model = Counter[Tuple[Int, Int]]()
                for i in range(-Int(lo), 12 + Int(hi)):
                    for j in range(n):
                        var k = -1 if i < 0 else i // g
                        model[(k, j)] += 1 + (i + 1) * n + j
                comptime for w in [1, 2, 4, 8, 16]:
                    var y = h.coarsen[0, w](g)
                    assert_equal(y.bins(), [12 // g, n])
                    assert_equal(y.bin_range(0), (0, 12))
                    assert_equal(y.total(), h.total())
                    for i in range(-Int(lo), 12 // g + Int(hi)):
                        for j in range(n):
                            assert_equal(Int(y.at([i, j])), model[(i, j)])


def test_chained_windows_and_refill() raises:
    var h = MixedHistogram(
        MixedAxes(
            (IntegerAxis(1, 17), CategoryAxis[String](["A", "B", "C", "D"]))
        )
    )
    for i in range(18):
        _ = h.fill((i, String("D")))
    var (s, lost) = h.slice[0](2, 14)
    assert_equal(lost, UInt64(0))
    var g = s.coarsen[0](2).coarsen[0](3).coarsen[1](2)
    assert_equal(g.bins(), [2, 2])
    assert_equal(g.bin_range(0), (2, 14))
    assert_equal(g.at([1, 1]), UInt64(6))
    assert_equal(g.indices((2, String("Z"))), [-1, 2])
    assert_equal(g.indices((3, String("A"))), [0, 0])
    assert_equal(g.indices((8, String("B"))), [0, 0])
    assert_equal(g.indices((9, String("C"))), [1, 1])
    assert_equal(g.indices((15, String("D"))), [2, 1])
    var (last, discarded) = g.slice[0](1, 2)
    assert_equal(last.bin_range(0), (8, 14))
    assert_equal(discarded, UInt64(0))
    var p = last.project[1, 0]()
    assert_equal(p.indices((String("C"), 9)), [1, 0])
    assert_true(p.fill((String("D"), 14)))
    assert_equal(p.at([1, 0]), UInt64(7))
    assert_equal(g.at([1, 1]), UInt64(6))
    assert_equal(h.total(), UInt64(18))


def test_weighted_variable_bins() raises:
    var axes = MixedAxes((VariableAxis([-3, -1, 0, 0.5, 4]),))
    var h = MixedHistogram[*type_of(axes).Axes, P=WeightedBins](axes^)
    _ = h.fill((-1.0,), -2.0)
    _ = h.fill((-3.0,), 3.0)
    _ = h.fill((0.5,), 4.0)
    var y = h.coarsen[0, 8](2)
    assert_equal(y.at([0]).sum_weights, 1.0)
    assert_equal(y.at([0]).sum_squares, 13.0)
    assert_equal(y.indices((0.0,)), [1])
    assert_equal(y.indices((4.0,)), [2])


def test_rejections_and_empty() raises:
    var h = MixedHistogram(MixedAxes((IntegerAxis(0, 4),)))
    for g in [Int.min, -1, 0, 3, 5, Int.max]:
        with assert_raises(error=HistogramError.invalid_window):
            _ = h.coarsen[0](g)
    _ = h.fill((0,), UInt64.max)
    _ = h.fill((1,))
    with assert_raises(error=HistogramError.count_overflow):
        _ = h.coarsen[0](2)
    assert_equal(h.at([0]), UInt64.max)
    assert_equal(h.at([1]), UInt64(1))
    var empty = MixedHistogram(MixedAxes((CategoryAxis[Int]([]),)))
    _ = empty.fill((17,))
    var y = empty.coarsen[0](Int.max)
    assert_equal(y.bins(), [0])
    assert_equal(y.at([0]), UInt64(1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
