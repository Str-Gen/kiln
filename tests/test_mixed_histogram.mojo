"""Tuple-key model across mixed classifications and every flow policy."""

from std.collections import Counter
from std.math import nan, inf
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import (
    Histogram,
    HistogramAccumulator,
    IntegerAxis,
    HistogramAxis,
    HistogramError,
    CategoryAxis,
    VariableAxis,
    MixedAxes,
    FlowBins,
    MixedHistogram,
    WeightedBins,
    ExcludedMass,
)


def test_all_flow_combinations() raises:
    for mask in range(32):
        var l = Bool(mask & 1)
        var r = Bool(mask & 2)
        var u = Bool(mask & 4)
        var v = Bool(mask & 8)
        var z = Bool(mask & 16)
        var axes = MixedAxes(
            (
                IntegerAxis(-1, 1),
                VariableAxis([0, 2, 5]),
                CategoryAxis[String](["A", "B"]),
            )
        )
        var table = MixedHistogram(
            axes^, [FlowBins(l, r), FlowBins(u, v), FlowBins(False, z)]
        )
        var n = 2 + Int(l) + Int(r)
        var m = 2 + Int(u) + Int(v)
        assert_equal(table.shape(), [n, m, 2 + Int(z)])
        assert_equal(table.bins(), [2, 2, 2])
        assert_equal(len(table), n * m * (2 + Int(z)))
        var model = Counter[Tuple[Int, Int, Int]]()
        var accepted = 0
        for i in range(-4, 5):
            for j in range(-2, 8):
                for k in range(3):
                    var x = max(-1, min(i + 1, 2))
                    var y = -1 if j < 0 else 0 if j < 2 else 1 if j < 5 else 2
                    var word = String("A" if k == 0 else "B" if k == 1 else "C")
                    var amount = (i + 4) * 11 + j + 3
                    var allowed = (
                        (x >= 0 or l)
                        and (x < 2 or r)
                        and (y >= 0 or u)
                        and (y < 2 or v)
                        and (k < 2 or z)
                    )
                    assert_equal(
                        table.fill((i, Float64(j), word^), UInt64(amount)),
                        allowed,
                    )
                    if allowed:
                        model[(x, y, k)] += amount
                        accepted += amount
        var total = 0
        for i in range(-Int(l), 2 + Int(r)):
            for j in range(-Int(u), 2 + Int(v)):
                for k in range(2 + Int(z)):
                    var value = Int(table.at([i, j, k]))
                    assert_equal(value, model[(i, j, k)])
                    total += value
        assert_equal(accepted, total)
        assert_equal(table.total(), UInt64(total))


def test_default_flow_and_weight_policy() raises:
    var axes = MixedAxes(
        (HistogramAxis(4, 0, 1, overflow=False), CategoryAxis[Int]([8, 3]))
    )
    var h = MixedHistogram[*type_of(axes).Axes, P=WeightedBins](axes^)
    assert_equal(h.shape(), [5, 3])
    assert_true(h.flows(0).underflow)
    assert_false(h.flows(0).overflow)
    assert_false(h.flows(1).underflow)
    assert_true(h.flows(1).overflow)
    assert_false(h.fill((1.0, 8), nan[.float64]()))
    assert_false(h.fill((nan[.float64](), 8)))
    assert_true(h.fill((-inf[.float64](), 9), -1.5))
    assert_true(h.fill((-1.0, 9)))
    assert_equal(h.at([-1, 2]).sum_weights, -0.5)
    assert_equal(h.at([-1, 2]).sum_squares, 3.25)
    with assert_raises(error=HistogramError.invalid_weight):
        _ = h.fill((0.5, 3), inf[.float64]())
    with assert_raises(error=HistogramError.weight_overflow):
        _ = h.fill((-1.0, 9), Float64.max_finite)
    assert_equal(h.total().sum_weights, -0.5)
    assert_equal(h.total().sum_squares, 3.25)
    var copy = h.copy()
    _ = copy.fill((-1.0, 9))
    assert_equal(h.at([-1, 2]).sum_weights, -0.5)
    assert_equal(copy.at([-1, 2]).sum_weights, 0.5)


def test_disabled_and_empty_dimensions() raises:
    var a = MixedAxes((IntegerAxis(0, 1), CategoryAxis[Int]([])))
    var h = MixedHistogram(a.copy())
    assert_true(h.fill((0, 5)))
    assert_equal(h.at([0, 0]), UInt64(1))
    var off = FlowBins(False, False)
    var empty = MixedHistogram(a.copy(), [off, off])
    assert_false(empty.fill((0, 1)))
    assert_equal(len(empty), 0)
    assert_equal(empty.total(), UInt64(0))
    with assert_raises(error=HistogramError.invalid_axis):
        _ = MixedHistogram(a^, [off, FlowBins(True, True)])
    with assert_raises(error=HistogramError.invalid_index):
        _ = empty.at([0, 0])
    for i in [Int.min, -2, 2, Int.max]:
        with assert_raises(error=HistogramError.invalid_index):
            _ = h.at([i, 0])
        with assert_raises(error=HistogramError.invalid_axis):
            _ = h.flows(i)


def test_atomic_failures() raises:
    var h = MixedHistogram(MixedAxes((IntegerAxis(-1, 1),)))
    assert_true(h.fill((0,), UInt64.max))
    with assert_raises(error=HistogramError.count_overflow):
        _ = h.fill((0,))
    assert_equal(h.total(), UInt64.max)
    _ = h.fill((-1,))
    with assert_raises(error=HistogramError.count_overflow):
        _ = h.total()
    assert_equal(h.at([0]), UInt64(1))
    assert_equal(h.at([1]), UInt64.max)
    var huge = MixedAxes((IntegerAxis(0, Int.max - 2), IntegerAxis(0, 1)))
    with assert_raises(error=HistogramError.storage_bounds):
        _ = MixedHistogram(huge^)


struct _Last(HistogramAccumulator):
    # Rightmost nonzero, associative with identity zero, order-sensitive.
    comptime Input = Int
    comptime Cell = Int
    comptime Output = Int

    @staticmethod
    def empty() -> Int:
        return 0

    @staticmethod
    def unit() -> Int:
        return 1

    @staticmethod
    def add(a: Int, b: Int) raises HistogramError -> Int:
        return b if b else a

    @staticmethod
    def merge(a: Int, b: Int) raises HistogramError -> Int:
        return b if b else a

    @staticmethod
    def result(a: Int) -> Int:
        return a


def test_ordered_transforms() raises:
    var a = MixedHistogram[IntegerAxis, P=_Last](
        MixedAxes((IntegerAxis(0, 5),))
    )
    var b = a.copy()
    for i in range(4, -1, -1):
        _ = a.fill((i,), i + 1)
    _ = b.fill((0,), 27)
    assert_equal(a.merged[8](b).at([0]), 27)
    assert_equal(b.merged[8](a).at([0]), 1)
    var (g, _) = a.rebin[0, 8](2)
    assert_equal(g.at([0]), 2)
    assert_equal(g.at([1]), 4)
    assert_equal(g.at([2]), 5)
    var p = g^.permute[0]()
    assert_equal(p.total(), 5)


def test_ordered_total() raises:
    var h = MixedHistogram[IntegerAxis, CategoryAxis[Int], P=_Last](
        MixedAxes((IntegerAxis(0, 2), CategoryAxis[Int]([0, 1])))
    )
    _ = h.fill((1, 0), 17)
    _ = h.fill((1, 0), 19)
    _ = h.fill((0, 2), 12)
    _ = h.fill((-1, 1))
    assert_equal(h.total(), 19)
    assert_equal(h.indices((1, 0)), [1, 0])
    _ = h.fill((3, 0), 23)
    assert_equal(h.total(), 23)


def test_ordered_slice() raises:
    var h = MixedHistogram[IntegerAxis, CategoryAxis[Int], P=_Last](
        MixedAxes((IntegerAxis(0, 3), CategoryAxis[Int]([2, 4, 6])))
    )
    # Fill in reverse physical order. The category overflow receives
    # the low exclusions followed by the high ones within each row.
    for i in [3, 2, 1, 0, -1]:
        _ = h.fill((i, 6), 20 + i)
        _ = h.fill((i, 4), 30 + i)
        _ = h.fill((i, 2), 10 + i)
    var (s, dropped) = h.slice[1, 8](1, 2)
    assert_equal(dropped, 0)
    for i in range(-1, 4):
        assert_equal(s.at([i, 1]), 20 + i)
    var (_, last) = h.slice[1](1, 2, ExcludedMass.discard)
    assert_equal(last, 23)
    var (t, _) = h.slice[0, 4](1, 2)
    assert_equal(t.at([-1, 1]), 30)
    assert_equal(t.at([1, 1]), 33)


def test_ordered_projection() raises:
    var h = MixedHistogram[
        IntegerAxis, CategoryAxis[Int], IntegerAxis, P=_Last
    ](
        MixedAxes(
            (
                IntegerAxis(0, 3),
                CategoryAxis[Int]([2, 4, 6]),
                IntegerAxis(-1, 4),
            )
        )
    )
    for i in [3, 2, 1, 0, -1]:
        for j in [8, 6, 4, 2]:
            for k in [4, 3, 2, 1, 0, -1, -2]:
                _ = h.fill((i, j, k), 100 * (i + 2) + 10 * j + k)
    assert_equal(h.project[1, width=8]().at([0]), 524)
    assert_equal(h.project[1, width=8](inner=True).at([0]), 423)
    assert_equal(h.project[2, 0]().at([-1, 1]), 378)
    assert_equal(h.project[0, 2, width=4](inner=True).at([1, 0]), 359)


def test_same_axes_as_regular_histogram() raises:
    for m in range(16):
        var a = HistogramAxis(
            4, -2, 2, underflow=Bool(m & 1), overflow=Bool(m & 2)
        )
        var b = HistogramAxis(
            3, 0, 3, underflow=Bool(m & 4), overflow=Bool(m & 8)
        )
        var old = Histogram[2]([a, b])
        var new = MixedHistogram(MixedAxes((a, b)))
        assert_equal(old.shape(), new.shape())
        for i in range(-6, 7):
            for j in range(-4, 9):
                var x = Float64(i) / 2
                var y = Float64(j) / 2
                assert_equal(old.indices([x, y]), new.indices((x, y)))
                assert_equal(old.fill([x, y]), new.fill((x, y)))
        for i in range(-Int(a.has_underflow()), len(a) + Int(a.has_overflow())):
            for j in range(
                -Int(b.has_underflow()), len(b) + Int(b.has_overflow())
            ):
                assert_equal(old.at([i, j]), new.at([i, j]))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
