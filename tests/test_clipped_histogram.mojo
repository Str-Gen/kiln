"""Redistribute clipped mass one full round at a time."""

from std.collections import Array
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    GrayView,
    ImageError,
    clipped_histogram,
    clipped_histogram_map,
    equalize_clipped,
    equalize_histogram,
)


comptime Counts = Array[Int, 256]


def _model(counts: Counts, n: Int, factor: Int) -> Counts:
    var cap = (n * factor + 255) // 256
    var outp = Counts(fill=0)
    var remaining = n
    for i in range(256):
        outp[i] = min(counts[i], cap)
        remaining -= outp[i]
    while remaining > 0:
        var open_bins = List[Int]()
        for i in range(256):
            if outp[i] < cap:
                open_bins.append(i)
        if remaining < len(open_bins):
            for k in range(remaining):
                outp[
                    open_bins[(2 * k + 1) * len(open_bins) // (2 * remaining)]
                ] += 1
            break
        for i in open_bins:
            outp[i] += 1
        remaining -= len(open_bins)
    return outp^


def _check(counts: Counts, n: Int, factor: Int) raises:
    var expected = _model(counts, n, factor)
    var got = clipped_histogram(Span(counts), factor)
    var total = 0
    var cap = (n * factor + 255) // 256
    for i in range(256):
        assert_equal(got[i], expected[i])
        assert_true(0 <= got[i] and got[i] <= cap)
        total += got[i]
    assert_equal(total, n)


def test_distributions_and_caps() raises:
    var u = UInt64(20261230)
    for k in range(256):
        var counts = Counts(fill=0)
        var n = k * 17 + 1
        for _ in range(n):
            u = u * 6364136223846793005 + 1442695040888963407
            counts[Int((u >> 32) % UInt64(k % 55 + 1))] += 1
        counts[121] += k * 15
        n += k * 15
        var saved = counts.copy()
        for factor in [1, 2, 3, k + 1, 19, 128, 255, 256]:
            _check(counts, n, factor)
        for i in range(256):
            assert_equal(counts[i], saved[i])


def test_excess_and_exact_rounds() raises:
    for n in [0, 1, 2, 3, 33, 255, 256, 257, 511, 512, 2048, 8191]:
        var counts = Counts(fill=0)
        counts[121] = n
        for factor in [1, 2, 3, 32, 63, 255, 256]:
            _check(counts, n, factor)
    var staircase = Counts(fill=0)
    var total = 0
    for i in range(256):
        staircase[i] = i * i // 16
        total += staircase[i]
    _check(staircase, total, 1)
    _check(staircase, total, 2)


def test_machine_limits_and_invalid_inputs() raises:
    var huge = Counts(fill=0)
    huge[222] = Int.max
    for factor in [1, 2, 127, 254, 255, 256]:
        var counts = clipped_histogram(Span(huge), factor)
        var cap = (
            Int.max
            - (Int.max // 256) * (256 - factor)
            - (255 * (256 - factor)) // 256
        )
        var total = 0
        for i in range(256):
            assert_true(0 <= counts[i] and counts[i] <= cap)
            total += counts[i]
        assert_equal(total, Int.max)
        assert_equal(counts[222], cap)
    huge[3] = 1
    with assert_raises(error=ImageError.invalid_histogram()):
        _ = clipped_histogram(Span(huge), 2)
    huge[3] = -1
    with assert_raises(error=ImageError.invalid_histogram()):
        _ = clipped_histogram(Span(huge), 2)
    with assert_raises(error=ImageError.invalid_histogram()):
        _ = clipped_histogram(Span(huge)[:255], 2)
    var empty = List[UInt8]()
    var none = GrayView(Span(empty), 0, Int.max)
    for f in [Int.min, -1, 0, 257, Int.max]:
        with assert_raises(error=ImageError.invalid_histogram()):
            _ = equalize_clipped(none, f)
    assert_equal(len(equalize_clipped(none, 1)), 0)
    var levels = clipped_histogram_map(none, 256)
    assert_equal(levels[66], UInt8(66))


def test_equalization_from_explicit_cumulative_counts() raises:
    for w in range(1, 36):
        var pitch = w + 3
        var data = List[UInt8](length=pitch * 5, fill=244)
        var counts = Counts(fill=0)
        var logical = List[UInt8]()
        for y in range(5):
            for x in range(w):
                var v = UInt8(37 if x % 3 else (x + 41 * y) % 256)
                data[1 + (4 - y) * pitch + x] = v
                counts[Int(v)] += 1
                logical.append(v)
        var saved = data.copy()
        var src = GrayView(
            Span(data), w, 5, stride=-pitch, offset=1 + 4 * pitch
        )
        assert_equal(equalize_clipped(src, 256), equalize_histogram(src))
        for factor in [1, 3, 19, 249, 256]:
            var model = _model(counts, 5 * w, factor)
            var seen = 0
            var lut = clipped_histogram_map(src, factor)
            var values = List[UInt8]()
            for i in range(256):
                seen += model[i]
                values.append(UInt8(seen * 255 // (5 * w)))
                assert_equal(lut[UInt8(i)], values[i])
            var expected = List[UInt8]()
            for v in logical:
                expected.append(values[Int(v)])
            comptime for width in [1, 2, 4, 8, 16]:
                assert_equal(equalize_clipped[width](src, factor), expected)
        assert_equal(data, saved)


def test_cdf_rounding_near_every_integer() raises:
    for n in [255, 256, 257, 1020, 2047, 4095, 4096, 4097, 65535, 65537]:
        for shift in [-1, 0, 1]:
            var data = List[UInt8](capacity=n)
            for i in range(256):
                var stop = n if i == 255 else min(
                    n, max(0, i * n // 255 + shift)
                )
                while len(data) < stop:
                    data.append(UInt8(i))
            var levels = clipped_histogram_map(GrayView(Span(data), n, 1), 256)
            for i in range(256):
                var count = n if i == 255 else min(
                    n, max(0, i * n // 255 + shift)
                )
                assert_equal(Int(levels[UInt8(i)]), count * 255 // n)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
