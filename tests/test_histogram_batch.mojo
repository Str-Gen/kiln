from std.collections import ImmSpan
from std.math import inf, iota, nan, nextafter
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    DenseRows,
    Histogram,
    HistogramAxis,
    HistogramError,
    MatrixView,
    WeightedBins,
    WeightedHistogram,
    BinWindow,
    reduce_histogram,
    fill_histogram,
)


def _check[w: Int](n: Int) raises:
    var a = HistogramAxis(3, -1, 2, overflow=False)
    var b = HistogramAxis(2, 0, 2)
    var h = Histogram[2, WeightedBins]([a, b])
    var model = WeightedHistogram([0, 1, 2])
    var pad = List[Float64](length=2 * n + 2, fill=nan[.float64]())
    var weights = List[Float64](length=n + 2, fill=inf[.float64]())
    var xs = [
        -inf[.float64](),
        -1,
        0,
        nextafter(Float64(2), Float64(0)),
        2,
        inf[.float64](),
        nan[.float64](),
    ]
    var expected = 0
    var manual = h.copy()
    for i in range(n):
        var x = xs[i % len(xs)]
        var y = Float64(i % 4) - 1
        pad[1 + i] = x
        pad[1 + n + i] = y
        if x < 2:
            weights[1 + i] = Float64(i % 11 - 4) / 8
            model.fill(y, weights[1 + i])
            expected += 1
        _ = manual.fill([x, y], weights[1 + i])
    var m = MatrixView(ImmSpan(pad), 2, n, offset=1)
    assert_equal(fill_histogram[w](h, m, ImmSpan(weights)[1 : n + 1]), expected)
    for j in range(-1, 3):
        var total = Float64(0)
        for i in range(-1, 3):
            var value = h.at([i, j])
            assert_equal(value.sum_weights, manual.at([i, j]).sum_weights)
            assert_equal(value.sum_squares, manual.at([i, j]).sum_squares)
            total += value.sum_weights
        var check = model.underflow() if j < 0 else (
            model.overflow() if j == 2 else model[j]
        )
        assert_equal(total, check.sum_weights)
    var reverse = MatrixView(
        ImmSpan(pad), 2, n, offset=n, row_stride=n, col_stride=-1
    )
    var counts = Histogram[2]([a, b])
    assert_equal(fill_histogram[w](counts, reverse), expected)
    for i in range(-1, 3):
        for j in range(-1, 3):
            var count = 0
            for k in range(n):
                if a.index(pad[1 + k]) == i and b.index(pad[1 + n + k]) == j:
                    count += 1
            assert_equal(counts.at([i, j]), UInt64(count))


def test_tails_and_strides() raises:
    comptime for w in [1, 2, 4, 8, 16]:
        for n in [0, 1, 2, 3, 7, 8, 9, 13, 16, 17, 31, 64, 65]:
            _check[w](n)


@fieldwise_init
struct _Generated(DenseRows):
    def rows(self) -> Int:
        return 2

    def cols(self) -> Int:
        return 13

    def row_block[
        width: Int
    ](self, row: Int, col: Int) -> SIMD[.float64, width]:
        return (iota[.int, width](col) % 2).cast[.float64]() + Float64(row)


def test_generated_collisions_and_prefix() raises:
    var a = HistogramAxis(3, 0, 3)
    var h = Histogram[2]([a, a])
    var amounts = List[UInt64](length=13, fill=2)
    amounts[6] = UInt64.max
    with assert_raises(error=HistogramError.count_overflow):
        _ = fill_histogram[8](h, _Generated(), amounts)
    assert_equal(h.at([0, 1]), 6)
    assert_equal(h.at([1, 2]), 6)
    with assert_raises(error=HistogramError.length_mismatch):
        _ = fill_histogram[8](h, _Generated(), ImmSpan(amounts)[1:])
    var w = Histogram[2, WeightedBins]([a, a])
    var weights = List[Float64](length=13, fill=1)
    weights[9] = nan[.float64]()
    with assert_raises(error=HistogramError.invalid_weight):
        _ = fill_histogram[4](w, _Generated(), weights)
    assert_equal(w.at([0, 1]).sum_weights, 5)
    assert_equal(w.at([1, 2]).sum_weights, 4)
    var bad = Histogram[1]([a])
    with assert_raises(error=HistogramError.invalid_shape):
        _ = fill_histogram[2](bad, _Generated(), ImmSpan(amounts)[1:])


def test_batch_after_grouping() raises:
    var h = Histogram[1]([HistogramAxis(17, 0, 17)])
    var r = reduce_histogram(h, [BinWindow(2, 16, 3)])
    var values = List[Float64](
        length=65, fill_with=lambda i: Float64(i % 20 - 1)
    )
    values[15] = nan[.float64]()
    var rows = MatrixView(ImmSpan(values), 1, len(values))
    var manual = r.bins.copy()
    for x in values:
        _ = manual.fill([x])
    assert_equal(fill_histogram[8](r.bins, rows), 65)
    for i in range(-1, 5):
        assert_equal(r.bins.at([i]), manual.at([i]))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
