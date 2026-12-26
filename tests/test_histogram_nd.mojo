from std.collections import Array, Counter
from std.math import inf, nan, nextafter
from std.testing import (
    TestSuite,
    assert_equal,
    assert_false,
    assert_raises,
    assert_true,
)

from datastructures import (
    Histogram,
    HistogramAccumulator,
    HistogramAxis,
    HistogramError,
    WeightedBins,
)


def test_all_flow_combinations() raises:
    for mask in range(64):
        var axes = Array[HistogramAxis, 3](fill=HistogramAxis(1, 0, 1))
        var cells = 1
        for d in range(3):
            var below = Bool(mask & (1 << (d * 2)))
            var above = Bool(mask & (2 << (d * 2)))
            axes[d] = HistogramAxis(
                d + 1, 0, Float64(d + 1), underflow=below, overflow=above
            )
            cells *= d + 1 + Int(below) + Int(above)
        var h = Histogram[3](axes)
        assert_equal(len(h), cells)
        var model = Counter[Tuple[Int, Int, Int]]()
        for i in range(-2, 3):
            for j in range(-2, 4):
                for k in range(-2, 5):
                    var x = max(-1, min(i, 1))
                    var y = max(-1, min(j, 2))
                    var z = max(-1, min(k, 3))
                    var accept = (
                        (x != -1 or Bool(mask & 1))
                        and (x != 1 or Bool(mask & 2))
                        and (y != -1 or Bool(mask & 4))
                        and (y != 2 or Bool(mask & 8))
                        and (z != -1 or Bool(mask & 16))
                        and (z != 3 or Bool(mask & 32))
                    )
                    var point: Array[Float64, 3] = [
                        Float64(i),
                        Float64(j),
                        Float64(k),
                    ]
                    assert_equal(h.indices(point), [x, y, z])
                    assert_equal(h.fill(point), accept)
                    if accept:
                        model[(x, y, z)] += 1
                        assert_equal(h.at([x, y, z]), UInt64(model[(x, y, z)]))
                    else:
                        with assert_raises(error=HistogramError.invalid_index):
                            _ = h.at([x, y, z])


def test_axis_resolution_and_shape() raises:
    var a = HistogramAxis(4, -2, 2)
    assert_equal(a.index(-inf[.float64]()), -1)
    assert_equal(a.index(-2), 0)
    assert_equal(a.index(nextafter(Float64(2), Float64(0))), 3)
    assert_equal(a.index(2), 4)
    assert_equal(a.index(inf[.float64]()), 4)
    assert_equal(a.index(nan[.float64]()), 4)
    var h = Histogram[4]([a, a, a, a])
    assert_equal(h.shape(), [6, 6, 6, 6])
    assert_equal(len(h.axis(2)), 4)
    with assert_raises(error=HistogramError.invalid_axis):
        _ = h.axis(4)
    with assert_raises(error=HistogramError.invalid_index):
        _ = h.at([0, -2, 0, 0])
    with assert_raises(error=HistogramError.invalid_index):
        _ = h.at([0, Int.max, 0, 0])
    for n in [-1, 0, Int.max]:
        with assert_raises(error=HistogramError.invalid_axis):
            _ = HistogramAxis(n, 0, 1)
    with assert_raises(error=HistogramError.invalid_axis):
        _ = HistogramAxis(3, 1, 1)
    var huge = HistogramAxis(1 << 32, 0, 1)
    with assert_raises(error=HistogramError.storage_bounds):
        _ = Histogram[2]([huge, huge])


def test_copy_errors_and_drops() raises:
    var a = HistogramAxis(2, 0, 2, overflow=False)
    var h = Histogram[1]([a])
    assert_true(h.fill([1], UInt64.max))
    var old = h.copy()
    assert_false(h.fill([2]))
    with assert_raises(error=HistogramError.count_overflow):
        _ = h.fill([1])
    assert_equal(h.at([1]), UInt64.max)
    _ = h.fill([-1])
    assert_equal(old.at([-1]), 0)
    var w = Histogram[1, WeightedBins]([a])
    assert_false(w.fill([2], nan[.float64]()))
    for value in [Float64(1.0e16), 1, -1.0e16]:
        assert_true(w.fill([1], value))
    assert_equal(w.at([1]).sum_weights, 1)
    with assert_raises(error=HistogramError.invalid_weight):
        _ = w.fill([1], inf[.float64]())
    with assert_raises(error=HistogramError.weight_overflow):
        _ = w.fill([1], 1.0e300)
    assert_equal(w.at([1]).sum_weights, 1)


struct _Any(HistogramAccumulator):
    comptime Input = Bool
    comptime Cell = Bool
    comptime Output = Bool

    @staticmethod
    def empty() -> Bool:
        return False

    @staticmethod
    def unit() -> Bool:
        return True

    @staticmethod
    def add(a: Bool, b: Bool) raises HistogramError -> Bool:
        return a or b

    @staticmethod
    def merge(a: Bool, b: Bool) raises HistogramError -> Bool:
        return a or b

    @staticmethod
    def result(a: Bool) -> Bool:
        return a


def test_user_accumulator() raises:
    var h = Histogram[1, _Any]([HistogramAxis(1, 0, 1)])
    _ = h.fill([0], False)
    assert_false(h.at([0]))
    _ = h.fill([0])
    _ = h.fill([0], False)
    assert_true(h.at([0]))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
