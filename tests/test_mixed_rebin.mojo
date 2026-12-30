"""Remainder policy, exact flow accounting and original-edge recovery."""

from std.collections import Counter
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import (
    IntegerAxis,
    VariableAxis,
    CategoryAxis,
    FlowBins,
    HistogramError,
    MixedAxes,
    MixedHistogram,
    ExcludedMass,
    RebinRemainder as Tail,
    WeightedBins,
)


def test_policies_and_flow_counts() raises:
    for m in range(4):
        var lo = Bool(m & 1)
        var hi = Bool(m & 2)
        for n in range(1, 14):
            var h = MixedHistogram(
                MixedAxes((IntegerAxis(0, n), IntegerAxis(0, 17))),
                [FlowBins(lo, hi), FlowBins(False, False)],
            )
            for i in range(-1, n + 1):
                for j in range(17):
                    _ = h.fill((i, j), UInt64(1 + (i + 1) * 17 + j))
            for g in [1, 2, 3, 7, 13, Int.max]:
                for tail in [Tail.keep, Tail.to_overflow]:
                    var partial = n % g
                    var end = n if tail == Tail.keep else n - partial
                    var size = end // g + Int(end % g != 0)
                    for mode in [ExcludedMass.to_flows, ExcludedMass.discard]:
                        var model = Counter[Tuple[Int, Int]]()
                        var lost = 0
                        for i in range(-Int(lo), n + Int(hi)):
                            for j in range(17):
                                var v = 1 + (i + 1) * 17 + j
                                if 0 <= i < end:
                                    model[(i // g, j)] += v
                                elif mode == ExcludedMass.to_flows and i < 0:
                                    model[(-1, j)] += v
                                elif mode == ExcludedMass.to_flows and hi:
                                    model[(size, j)] += v
                                else:
                                    lost += v
                        comptime for w in [1, 2, 4, 8, 16]:
                            var (y, dropped) = h.rebin[0, w](g, tail, mode)
                            assert_equal(dropped, UInt64(lost))
                            assert_equal(dropped + y.total(), h.total())
                            assert_equal(y.bins(), [size, 17])
                            assert_equal(y.bin_range(0), (0, end))
                            for k in range(-Int(lo), size + Int(hi)):
                                for j in range(17):
                                    assert_equal(
                                        Int(y.at([k, j])), model[(k, j)]
                                    )


def test_partial_chains_and_refill() raises:
    var h = MixedHistogram(MixedAxes((IntegerAxis(0, 13),)))
    for i in range(13):
        _ = h.fill((i,))
    var (s, _) = h.slice[0](1, 12)
    var (a, _) = s.rebin[0](3)
    assert_equal(a.bins(), [4])
    assert_equal(a.bin_range(0), (1, 12))
    assert_equal(a.at([3]), UInt64(2))
    var b = a.coarsen[0](2)
    assert_equal(b.bins(), [2])
    assert_equal(b.indices((6,)), [0])
    assert_equal(b.indices((7,)), [1])
    assert_equal(b.indices((11,)), [1])
    assert_equal(b.indices((12,)), [2])
    var (last, _) = a.slice[0](3, 4)
    assert_equal(last.bin_range(0), (10, 12))
    var (one, _) = last.rebin[0](Int.max)
    var (again, _) = one.rebin[0](Int.max)
    assert_equal(again.indices((9,)), [-1])
    assert_equal(again.indices((10,)), [0])
    assert_equal(again.indices((12,)), [1])
    assert_true(again.fill((11,)))
    assert_equal(again.at([0]), UInt64(3))
    var (empty, _) = again.rebin[0](2, Tail.to_overflow)
    assert_equal(empty.bins(), [0])
    assert_equal(empty.bin_range(0), (10, 10))
    assert_equal(empty.indices((10,)), [0])
    assert_equal(empty.indices((9,)), [-1])
    assert_equal(empty.total(), again.total())


def test_empty_and_disabled() raises:
    var none = FlowBins(False, False)
    var axes = MixedAxes((CategoryAxis[Int]([11, 17, 23]),))
    var h = MixedHistogram[*type_of(axes).Axes, P=WeightedBins](axes^, [none])
    _ = h.fill((23,), -0.5)
    _ = h.fill((17,), 2.0)
    var (none_kept, lost) = h.rebin[0](4, Tail.to_overflow)
    assert_equal(len(none_kept), 0)
    assert_equal(lost.sum_weights, 1.5)
    assert_equal(lost.sum_squares, 4.25)
    assert_false(none_kept.fill((11,)))
    var e = MixedHistogram(MixedAxes((CategoryAxis[Int]([]),)))
    _ = e.fill((77,))
    var (y, z) = e.rebin[0](2, Tail.require_exact, ExcludedMass.discard)
    assert_equal(z, UInt64(1))
    assert_equal(y.total(), UInt64(0))


def test_checked_discard() raises:
    var h = MixedHistogram(MixedAxes((IntegerAxis(0, 3),)))
    for bad in [Int.min, -2, 0]:
        with assert_raises(error=HistogramError.invalid_window):
            _ = h.rebin[0](bad)
    with assert_raises(error=HistogramError.invalid_window):
        _ = h.rebin[0](2, Tail.require_exact)
    _ = h.fill((2,), UInt64.max)
    _ = h.fill((3,))
    for mode in [ExcludedMass.to_flows, ExcludedMass.discard]:
        with assert_raises(error=HistogramError.count_overflow):
            _ = h.rebin[0, 4](2, Tail.to_overflow, mode)
    assert_equal(h.at([2]), UInt64.max)
    assert_equal(h.at([3]), UInt64(1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
