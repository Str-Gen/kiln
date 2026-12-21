from std.collections import Counter
from std.math import inf, nan, nextafter
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_false, assert_raises

from datastructures import IntSum, RegularAxis, RegularHistogram, exclusive_scan


def test_bad_axes_and_indices() raises:
    for bins in [-1, 0, (1 << 53) + 1, Int.max]:
        with assert_raises():
            _ = RegularHistogram(bins, 0, 1)
    var infinity = inf[.float64]()
    var largest = nextafter(infinity, Float64(0))
    for value in [infinity, -infinity, nan[.float64]()]:
        with assert_raises():
            _ = RegularAxis(4, value, 1)
        with assert_raises():
            _ = RegularAxis(4, 0, value)
    with assert_raises():
        _ = RegularAxis(1, -largest, largest)
    with assert_raises():
        _ = RegularAxis(1, 0, -0.0)
    with assert_raises():
        _ = RegularAxis(1, 1, 0)
    with assert_raises():
        _ = RegularAxis(2, 1, nextafter(Float64(1), infinity))
    with assert_raises():
        _ = RegularAxis(2, 0, nextafter(Float64(0), infinity))
    with assert_raises():
        _ = RegularAxis(3, 0, 2 * nextafter(Float64(0), infinity))
    var histogram = RegularHistogram(3, 0, 1)
    for i in [Int.min, -1, 3, 4, Int.max]:
        with assert_raises():
            _ = histogram[i]


def _walk(x: Float64, bins: Int) -> Int:
    # Label flows 0 and B+1. The dyadic grid [0,1) has exact edges.
    for i in range(bins + 1):
        if x < Float64(i) / Float64(bins):
            return i
    return bins + 1


def test_edges_and_frequencies() raises:
    var infinity = inf[.float64]()
    for bins in [1, 2, 4, 8, 32, 128]:
        var axis = RegularAxis(bins, 0, 1)
        var histogram = RegularHistogram(bins, 0, 1)
        var values: List[Float64] = [-infinity, -0.0, infinity, nan[.float64]()]
        for i in range(bins + 1):
            var edge = Float64(i) / Float64(bins)
            values.append(nextafter(edge, -infinity))
            values.append(edge)
            values.append(nextafter(edge, infinity))
        var labels = List[Int]()
        for x in values:
            var label = _walk(x, bins)
            labels.append(label)
            if label == 0 or label == bins + 1:
                assert_false(Bool(axis.index(x)))
            else:
                assert_equal(axis.index(x).or_else(-1), label - 1)
        var expected = Counter[Int](labels)
        histogram.fill_many(Span(values))
        assert_equal(len(histogram), bins)
        assert_equal(histogram.underflow(), UInt64(expected[0]))
        assert_equal(histogram.overflow(), UInt64(expected[bins + 1]))
        var total = histogram.underflow() + histogram.overflow()
        for i in range(bins):
            assert_equal(histogram[i], UInt64(expected[i + 1]))
            total += histogram[i]
        assert_equal(total, UInt64(len(values)))


def test_rounding_and_offset_conversion() raises:
    var axis = RegularAxis(4, -1, 1)
    var tiny = nextafter(Float64(0), Float64(1))
    # -tiny + 1 rounds to one. The normalized interior edge selects bin 2.
    assert_equal(axis.index(-tiny).or_else(-1), 2)
    assert_equal(axis.index(nextafter(Float64(1), Float64(0))).or_else(-1), 3)
    assert_false(Bool(RegularAxis(2, 0, 2).index(-tiny)))
    assert_equal(RegularAxis(2, 0, 2 * tiny).index(tiny).or_else(-1), 1)
    var histogram = RegularHistogram(3, 0, 3)
    histogram.fill(0, 2)
    histogram.fill(2, 5)
    histogram.fill(-1, UInt64.max)
    var counts = histogram.counts_for_scan()
    assert_equal(counts, [2, 0, 5])
    assert_equal(exclusive_scan[IntSum](Span(counts)), [0, 2, 2])
    histogram.fill(1, UInt64(Int.max) - 7)
    assert_equal(histogram.counts_for_scan()[1], Int.max - 7)
    histogram.fill(2)
    with assert_raises():
        _ = histogram.counts_for_scan()
    histogram.reset()
    histogram.fill(0, UInt64.max)
    with assert_raises():
        _ = histogram.counts_for_scan()


def test_overflow_and_atomic_merge() raises:
    var histogram = RegularHistogram(2, 0, 2)
    histogram.fill(1, UInt64.max - 1)
    histogram.fill(1, 0)
    with assert_raises():
        histogram.fill(1, 2)
    assert_equal(histogram[1], UInt64.max - 1)
    var values: List[Float64] = [-1, 1, 0, 1, 2]
    with assert_raises():
        histogram.fill_many(Span(values))
    assert_equal(histogram[0], UInt64(1))
    assert_equal(histogram[1], UInt64.max)
    assert_equal(histogram.underflow(), UInt64(1))
    assert_equal(histogram.overflow(), UInt64(0))

    var other = RegularHistogram(2, 0, 2)
    other.fill_many(Span(values))
    with assert_raises():
        histogram.merge(other)
    assert_equal(histogram[0], UInt64(1))
    assert_equal(histogram[1], UInt64.max)
    assert_equal(histogram.underflow(), UInt64(1))
    assert_equal(other[1], UInt64(2))
    histogram.reset()
    histogram.fill(2, UInt64.max)
    with assert_raises():
        histogram.merge(other)
    assert_equal(histogram[0], UInt64(0))
    assert_equal(histogram.underflow(), UInt64(0))
    assert_equal(histogram.overflow(), UInt64.max)
    for wrong in [
        RegularHistogram(3, 0, 2),
        RegularHistogram(2, -1, 2),
        RegularHistogram(2, 0, 3),
    ]:
        with assert_raises():
            other.merge(wrong)
    assert_equal(other[1], UInt64(2))


def _check_batches[width: Int]() raises:
    var infinity = inf[.float64]()
    var state = UInt64(20261221)
    for bins in [1, 3, 16, 17, 65]:
        for n in [0, 1, width - 1, width, width + 1, 2 * width, 79, 2053]:
            var values: List[Float64] = [infinity]
            for i in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                if i < 2 * width:
                    values.append(0.25)
                elif i % 13 == 0:
                    values.append(nan[.float64]())
                elif i % 5 == 0:
                    values.append(infinity if i % 2 else -infinity)
                else:
                    values.append(Float64(Int(state >> 48) - 32768) / 1024)
            values.append(-infinity)
            var batch = Span(values)[1 : n + 1]
            var scalar = RegularHistogram(bins, -16, 16)
            for x in batch:
                scalar.fill(x)
            var left = RegularHistogram(bins, -16, 16)
            var right = left.copy()
            left.fill_many[width](batch[: n // 3])
            right.fill_many[width](batch[n // 3 :])
            left.merge(right)
            right.reset()
            assert_equal(left.underflow(), scalar.underflow())
            assert_equal(left.overflow(), scalar.overflow())
            assert_equal(right.underflow() + right.overflow(), UInt64(0))
            for i in range(bins):
                assert_equal(left[i], scalar[i])
                assert_equal(right[i], UInt64(0))

    for lane in range(width):
        var hot = RegularHistogram(2, 0, 2)
        var repeated = List[Float64](length=2 * width, fill=1)
        hot.fill(1, UInt64.max - UInt64(width + lane))
        with assert_raises():
            hot.fill_many[width](Span(repeated))
        assert_equal(hot[1], UInt64.max)
        assert_equal(hot[0], UInt64(0))

    var extremes: List[Float64] = [
        -infinity,
        nextafter(Float64(-1), -infinity),
        -1,
        -0.5,
        nextafter(Float64(1), Float64(0)),
        1,
        infinity,
        nan[.float64](),
    ]
    var histogram = RegularHistogram(4, -1, 1)
    histogram.fill_many[width](Span(extremes))
    assert_equal(histogram.underflow(), UInt64(2))
    assert_equal(histogram.overflow(), UInt64(3))
    assert_equal(histogram.counts_for_scan(), [1, 1, 0, 1])


def test_batches_and_merges() raises:
    _check_batches[1]()
    _check_batches[2]()
    _check_batches[4]()
    _check_batches[8]()
    _check_batches[simd_width_of[Float64]()]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
