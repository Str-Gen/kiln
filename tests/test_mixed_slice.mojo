"""Slice logical bins of mixed axes and account for every excluded cell."""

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
    HistogramError,
    CategoryAxis,
    VariableAxis,
    MixedAxes,
    MixedHistogram,
    FlowBins,
    WeightedBins,
    ExcludedMass,
)


def _windows[w: Int]() raises:
    for m in range(4):
        var low = Bool(m & 1)
        var high = Bool(m & 2)
        for n in range(1, 19):
            var h = MixedHistogram(
                MixedAxes((IntegerAxis(0, 4), IntegerAxis(0, n))),
                [FlowBins(low, high), FlowBins(False, False)],
            )
            for i in range(-1, 5):
                for j in range(n):
                    _ = h.fill((i, j), UInt64(1 + (i + 1) * n + j))
            for begin in range(4):
                for end in range(begin + 1, 5):
                    for mode in [ExcludedMass.to_flows, ExcludedMass.discard]:
                        var (result, lost) = h.slice[0, w](begin, end, mode)
                        assert_equal(result.bins(), [end - begin, n])
                        assert_equal(result.bin_range(0), (begin, end))
                        assert_equal(result.bin_range(1), (0, n))
                        assert_equal(result.total() + lost, h.total())
                        var dropped = 0
                        for j in range(n):
                            var expected = List[Int](length=6, fill=0)
                            for i in range(-Int(low), 4 + Int(high)):
                                var mass = 1 + (i + 1) * n + j
                                if i >= begin and i < end:
                                    expected[1 + i - begin] += mass
                                elif mode == ExcludedMass.to_flows and (
                                    low if i < begin else high
                                ):
                                    expected[
                                        0 if i < begin else 1 + end - begin
                                    ] += mass
                                else:
                                    dropped += mass
                            for b in range(-Int(low), end - begin + Int(high)):
                                assert_equal(
                                    Int(result.at([b, j])), expected[b + 1]
                                )
                        assert_equal(Int(lost), dropped)


def test_all_windows_and_tails() raises:
    comptime for w in [1, 2, 4, 8, 16]:
        _windows[w]()


def test_categories_and_nested_origins() raises:
    var h = MixedHistogram(
        MixedAxes((CategoryAxis[Int]([11, 9, 7, 5]), IntegerAxis(-3, 4)))
    )
    for k in [11, 9, 7, 5, 0]:
        for j in range(-4, 5):
            _ = h.fill((k, j))
    var (a, lost) = h.slice[0](1, 3)
    assert_equal(lost, UInt64(0))
    assert_equal(a.indices((11, 0)), [2, 3])
    assert_equal(a.indices((7, 0)), [1, 3])
    assert_equal(a.indices((5, 0)), [2, 3])
    assert_equal(a.at([2, 3]), UInt64(3))
    var (b, lost2) = a.slice[1, 4](1, 6)
    var (c, lost3) = b.slice[1, 8](1, 3)
    assert_equal(lost2 + lost3, UInt64(0))
    assert_equal(c.bin_range(1), (2, 4))
    assert_equal(c.indices((9, -2)), [0, -1])
    assert_equal(c.indices((5, -1)), [2, 0])
    assert_equal(c.indices((7, 1)), [1, 2])
    assert_equal(c.total(), h.total())
    assert_equal(c.at([2, -1]), UInt64(9))
    assert_true(c.fill((11, -2)))
    assert_equal(c.at([2, -1]), UInt64(10))
    assert_equal(h.total(), UInt64(45))
    var (d, lost4) = h.slice[0](1, 3, ExcludedMass.discard)
    assert_equal(lost4, UInt64(27))
    assert_equal(d.at([2, 0]), UInt64(0))
    assert_true(d.fill((11, -3)))
    assert_equal(d.at([2, 0]), UInt64(1))


def test_weighted_and_ignored_flow() raises:
    var a = MixedAxes((VariableAxis([0, 5, 6, 8, 10]), HistogramAxis(4, 0, 4)))
    var h = MixedHistogram[*type_of(a).Axes, P=WeightedBins](
        a^, [FlowBins(False, True), FlowBins(True, True)]
    )
    for i in range(10):
        _ = h.fill((Float64(i), 1.0), Float64(i) - 4)
    var (s, lost) = h.slice[0, 8](1, 3)
    assert_equal(lost.sum_weights, -10.0)
    assert_equal(lost.sum_squares, 30.0)
    assert_equal(s.at([0, 1]).sum_weights, 1.0)
    assert_equal(s.at([1, 1]).sum_weights, 5.0)
    assert_equal(s.at([2, 1]).sum_weights, 9.0)
    assert_false(s.fill((4.0, 1.0)))
    assert_true(s.fill((8.0, 1.0)))
    assert_equal(s.at([2, 1]).sum_weights, 10.0)


def test_invalid_and_empty() raises:
    var off = FlowBins(False, False)
    var h = MixedHistogram(
        MixedAxes((IntegerAxis(0, 4), CategoryAxis[Int]([]))), [off, off]
    )
    var (s, lost) = h.slice[0](1, 4)
    assert_equal(s.shape(), [3, 0])
    assert_equal(s.total() + lost, UInt64(0))
    with assert_raises(error=HistogramError.invalid_axis):
        _ = s.bin_range(-1)
    with assert_raises(error=HistogramError.invalid_axis):
        _ = s.bin_range(2)
    for window in [(-1, 1), (3, 3), (3, 2), (0, 5), (Int.min, Int.max)]:
        with assert_raises(error=HistogramError.invalid_window):
            _ = h.slice[0](window[0], window[1])
    with assert_raises(error=HistogramError.invalid_window):
        _ = h.slice[1](0, 0)


def test_transactional_overflow_in_last_lane() raises:
    var h = MixedHistogram(MixedAxes((IntegerAxis(0, 4), IntegerAxis(0, 14))))
    _ = h.fill((-1, 14), UInt64.max)
    _ = h.fill((0, 14))
    comptime for w in [1, 2, 4, 8, 16]:
        for mode in [ExcludedMass.to_flows, ExcludedMass.discard]:
            with assert_raises(error=HistogramError.count_overflow):
                _ = h.slice[0, w](1, 4, mode)
    assert_equal(h.at([-1, 14]), UInt64.max)
    assert_equal(h.at([0, 14]), UInt64(1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
