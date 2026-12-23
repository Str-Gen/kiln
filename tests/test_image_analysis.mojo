"""Independent pixel models, exhaustive neighborhoods and exact ties."""

from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.collections import ImmSpan
from datastructures import (
    squared_distance_transform,
    NoSeeds,
    gray_erosion,
    gray_dilation,
    ImageError,
    otsu_threshold,
    otsu_from_histogram,
    binary_threshold,
    GrayView,
    equalize_histogram,
)


def _image_bytes(n: Int, seed: Int = 0) -> List[UInt8]:
    var data = List[UInt8](capacity=n)
    for i in range(n):
        data.append(UInt8((17 * i + 5 * seed + 3) % 251))
    return data^


def _check_equalized(values: ImmSpan[UInt8, _]) raises:
    var view = GrayView(values, len(values), 1)
    var actual = equalize_histogram(view)
    assert_equal(len(actual), len(values))
    for i in range(len(values)):
        var at_most = 0
        for j in range(len(values)):
            at_most += Int(values[j] <= values[i])
            if values[i] <= values[j]:
                assert_true(actual[i] <= actual[j])
        assert_equal(actual[i], UInt8(255 * at_most // len(values)))


def test_equalize_all_small_histograms() raises:
    for n in range(8):
        for a in range(n + 1):
            for b in range(n - a + 1):
                for c in range(n - a - b + 1):
                    var x = List[UInt8]()
                    for i in range(n):
                        x.append(
                            UInt8(
                                255 if i
                                < a else (
                                    0 if i
                                    < a + b else (128 if i < a + b + c else 127)
                                )
                            )
                        )
                    _check_equalized(x)
    var all_values = List[UInt8]()
    for level in range(256):
        all_values.append(UInt8(255 - level))
        var single = List[UInt8](length=3, fill=UInt8(level))
        assert_equal(
            equalize_histogram(GrayView(Span(single), 3, 1)),
            List[UInt8](length=3, fill=255),
        )
    _check_equalized(all_values)


def test_equalize_guards_reversal_and_ownership() raises:
    for w in range(9):
        for h in range(7):
            var pitch = w + 5
            var data = _image_bytes(7 + h * pitch)
            var saved = data.copy()
            var start = 3 + pitch * max(0, h - 1)
            var view = GrayView(Span(data), w, h, offset=start, stride=-pitch)
            var result = equalize_histogram(view)
            assert_equal(data, saved)
            data.clear()
            assert_equal(len(result), w * h)
            for y in range(h):
                for x in range(w):
                    var target = saved[start - pitch * y + x]
                    var count = 0
                    for j in range(h):
                        for i in range(w):
                            count += Int(saved[start - pitch * j + i] <= target)
                    assert_equal(
                        result[y * w + x], UInt8(255 * count // (w * h))
                    )
    var empty = List[UInt8]()
    assert_equal(len(equalize_histogram(GrayView(Span(empty), 0, Int.max))), 0)


def _minimum_scatter(values: ImmSpan[UInt8, _]) -> Int:
    # Within-class sum of squared deviations via all unordered pairs.
    var best = -1
    var best_num = 0
    var best_den = 1
    for cut in range(255):
        var low = 0
        var left = 0
        var right = 0
        for i in range(len(values)):
            var below = Int(values[i]) <= cut
            low += Int(below)
            for j in range(i):
                if below == (Int(values[j]) <= cut):
                    var diff = Int(values[i]) - Int(values[j])
                    if below:
                        left += diff * diff
                    else:
                        right += diff * diff
        var high = len(values) - low
        if low and high:
            var num = left * high + right * low
            var den = low * high
            if best < 0 or num * best_den < best_num * den:
                best = cut
                best_num = num
                best_den = den
    return best


def test_otsu_exhaustive_splits_and_plateaus() raises:
    for code in range(4096):
        var digits = code
        var values = List[UInt8]()
        for _ in range(6):
            var d = digits % 4
            digits //= 4
            values.append(UInt8(d if d < 3 else 255))
        var saved = values.copy()
        var img = GrayView(Span(values), 3, 2)
        var expected = _minimum_scatter(values)
        var cut = otsu_threshold(img)
        assert_equal(Bool(cut), expected >= 0)
        if cut:
            assert_equal(Int(cut.value()), expected)
            var mask = binary_threshold(img, cut.value())
            for i in range(6):
                assert_equal(
                    mask[i], UInt8(255 if Int(values[i]) > expected else 0)
                )
        assert_equal(values, saved)
    var flat: List[UInt8] = [17, 17, 17]
    var whole = GrayView(ImmSpan(flat), 3, 1)
    assert_true(not otsu_threshold(whole))
    assert_true(not otsu_threshold(whole.window(0, 0, 0, 1)))
    assert_equal(binary_threshold(whole, 17), List[UInt8](length=3, fill=0))
    assert_equal(binary_threshold(whole, 16), List[UInt8](length=3, fill=255))
    var pair: List[UInt8] = [1, 254]
    assert_equal(otsu_threshold(GrayView(Span(pair), 2, 1)).value(), UInt8(1))
    var balanced: List[UInt8] = [5, 10, 15]
    assert_equal(
        otsu_threshold(GrayView(Span(balanced), 3, 1)).value(), UInt8(5)
    )
    # A truncated class mean incorrectly separates 2 from both 0 and 1.
    # With real means the cuts at 0 and 1 tie on the three-level ramp.
    var ramp: List[UInt8] = [0, 1, 2]
    assert_equal(otsu_threshold(GrayView(Span(ramp), 3, 1)).value(), UInt8(0))
    var skew: List[UInt8] = [2, 1, 0, 0, 0, 0]
    var grid = GrayView(Span(skew), 3, 2)
    var exact = otsu_threshold(grid).value()
    assert_equal(exact, UInt8(0))
    var mask: List[UInt8] = [255, 255, 0, 0, 0, 0]
    assert_equal(binary_threshold(grid, exact), mask)


def test_otsu_extreme_histogram_counts() raises:
    var counts = List[Int](length=256, fill=0)
    assert_true(not otsu_from_histogram(counts))
    with assert_raises(error=ImageError.invalid_histogram()):
        _ = otsu_from_histogram(counts[:255])
    counts[0] = -1
    with assert_raises(error=ImageError.invalid_histogram()):
        _ = otsu_from_histogram(counts)
    counts[0] = Int.max
    assert_true(not otsu_from_histogram(counts))
    counts[255] = 1
    with assert_raises(error=ImageError.invalid_histogram()):
        _ = otsu_from_histogram(counts)
    counts[0] = 0
    counts[255] = 0
    # For equal spacing, merging the middle bin with the lighter
    # outside bin costs less. The +1 is invisible in Float64.
    var k = (Int.max - 1) // 3
    counts[50] = k
    counts[150] = k
    counts[250] = k
    assert_equal(otsu_from_histogram(counts).value(), UInt8(50))
    counts[250] += 1
    assert_equal(otsu_from_histogram(counts).value(), UInt8(150))
    counts[250] -= 1
    counts[50] += 1
    assert_equal(otsu_from_histogram(counts).value(), UInt8(50))
    assert_equal(counts[50], k + 1)
    counts.append(0)
    with assert_raises(error=ImageError.invalid_histogram()):
        _ = otsu_from_histogram(counts)


def test_threshold_unsigned_vectors_and_row_tails() raises:
    comptime native = simd_width_of[UInt8]()
    for n in range(2 * max(native, 64) + 2):
        var step = n + 5
        var data = List[UInt8]()
        for i in range(3 * step + 4):
            data.append(UInt8((i * 71 + n * 3) % 256))
        var saved = data.copy()
        for sign in [-1, 1]:
            var base = 1 + (2 * step if sign < 0 else 0)
            var img = GrayView(
                Span(data), n, 3, stride=sign * step, offset=base
            )
            for cut in [0, 1, 126, 127, 128, 254, 255]:
                var expected = List[UInt8]()
                for y in range(3):
                    for x in range(n):
                        var v = Int(saved[base + y * sign * step + x])
                        expected.append(UInt8(255 if v > cut else 0))
                assert_equal(binary_threshold(img, UInt8(cut)), expected)
                comptime for lanes in [2, 8, 16, 32, 64, native]:
                    assert_equal(
                        binary_threshold[lanes](img, UInt8(cut)), expected
                    )
        assert_equal(data, saved)


def test_otsu_rescaling_to_near_int_max() raises:
    # Scaling the histogram multiplies both within-class scores equally.
    # Work out the optimum on small inputs using pairwise scatter.
    var state = 807
    for n in range(2, 33):
        var scale = Int.max // n
        for _ in range(16):
            var values = List[UInt8]()
            var counts = List[Int](length=256, fill=0)
            for _ in range(n):
                state = (109 * state + 11) % 65521
                values.append(UInt8(state % 256))
                counts[state % 256] += scale
            var exact = _minimum_scatter(values)
            var found = otsu_from_histogram(counts)
            assert_equal(Bool(found), exact >= 0)
            if found:
                assert_equal(Int(found.value()), exact)


def test_morphology_naive_neighborhoods() raises:
    for w in range(7):
        for h in range(6):
            var pitch = w + 3
            var data = _image_bytes(5 + h * pitch)
            var saved = data.copy()
            var start = 1 + pitch * max(0, h - 1)
            var src = GrayView(Span(data), w, h, offset=start, stride=-pitch)
            for a in range(1, 9):
                for b in range(1, 8):
                    var low = gray_erosion(src, a, b)
                    var high = gray_dilation(src, a, b)
                    assert_equal(len(low), w * h)
                    assert_equal(len(high), w * h)
                    for y in range(h):
                        for x in range(w):
                            var lo = UInt8(255)
                            var hi = UInt8(0)
                            for dy in range(b):
                                var yy = y + dy - b // 2
                                for dx in range(a):
                                    var xx = x + dx - a // 2
                                    if (
                                        yy >= 0
                                        and yy < h
                                        and xx >= 0
                                        and xx < w
                                    ):
                                        var value = saved[
                                            start - yy * pitch + xx
                                        ]
                                        lo = min(lo, value)
                                        hi = max(hi, value)
                            assert_equal(low[y * w + x], lo)
                            assert_equal(high[y * w + x], hi)
            assert_equal(data, saved)


def test_morphology_complements_and_limits() raises:
    var values = List[UInt8]()
    var inverse = List[UInt8]()
    for i in range(65 * 33):
        var x = UInt8((i // 21) % 4 * 85)
        values.append(x)
        inverse.append(255 - x)
    var src = GrayView(ImmSpan(values), 65, 33)
    var complement = GrayView(ImmSpan(inverse), 65, 33)
    for a in [1, 2, 17, 65, 66, Int.max]:
        for b in [1, 3, 16, 33, Int.max]:
            var low = gray_erosion(src, a, b)
            var high = gray_dilation(complement, a, b)
            for i in range(len(values)):
                assert_equal(low[i], 255 - high[i])
    assert_equal(gray_erosion(src, 1, 1), values)
    assert_equal(
        gray_dilation(src, Int.max, Int.max),
        List[UInt8](length=len(values), fill=255),
    )
    for k in [0, -1, Int.min]:
        with assert_raises(error=ImageError.invalid_window()):
            _ = gray_erosion(src, 1, k)
        with assert_raises(error=ImageError.invalid_window()):
            _ = gray_dilation(src, k, 1)
    var empty = GrayView(Span(values), 0, Int.max)
    assert_equal(len(gray_erosion(empty, 1, 1)), 0)


def test_distance_exhaustive_masks() raises:
    for w in range(1, 5):
        for h in range(1, 4):
            var pitch = w + 3
            var start = 1 + (h - 1) * pitch
            for code in range(1 << (w * h)):
                var bytes = List[UInt8](length=3 + pitch * h, fill=255)
                for i in range(w * h):
                    bytes[start - (i // w) * pitch + i % w] = UInt8(
                        (code >> i) & 1
                    )
                var saved = bytes.copy()
                var src = GrayView(
                    Span(bytes), w, h, offset=start, stride=-pitch
                )
                var dist = squared_distance_transform(
                    src, empty=NoSeeds.infinity
                )
                assert_equal(len(dist), w * h)
                for y in range(h):
                    for x in range(w):
                        var expected = Int.max
                        for j in range(h):
                            for i in range(w):
                                if (code >> (j * w + i)) & 1:
                                    var d = (x - i) * (x - i) + (y - j) * (
                                        y - j
                                    )
                                    expected = min(expected, d)
                        assert_equal(dist[y * w + x], expected)
                assert_equal(bytes, saved)


def test_distance_empty_ties_and_wide_coordinates() raises:
    var data = List[UInt8](length=35, fill=0)
    var src = GrayView(Span(data), 7, 5)
    with assert_raises(error=ImageError.no_seeds()):
        _ = squared_distance_transform(src)
    src[0, 0] = 255
    src[6, 0] = 255
    src[3, 3] = 1
    var d = squared_distance_transform(src)
    assert_equal(d[3], 9)
    assert_equal(d[31], 1)
    assert_equal(d[34], 10)
    var empty = GrayView(Span(data), Int.max, 0)
    assert_equal(len(squared_distance_transform(empty)), 0)
    var long = List[UInt8](length=65539, fill=0)
    long[0] = 255
    for vertical in [False, True]:
        var view = GrayView(
            Span(long),
            1 if vertical else len(long),
            len(long) if vertical else 1,
        )
        var actual = squared_distance_transform(view)
        for i in range(len(long)):
            assert_equal(actual[i], i * i)


def test_distance_sparse_and_dense_rectangles() raises:
    for density in [1, 2, 7, 37, 97]:
        var w = 31
        var h = 13
        var data = List[UInt8]()
        for i in range(w * h):
            data.append(
                UInt8(255 if ((83 * i + 17) % 401) % density == 0 else 0)
            )
        var result = squared_distance_transform(GrayView(ImmSpan(data), w, h))
        for i in range(w * h):
            var expected = Int.max
            for j in range(w * h):
                if data[j] != 0:
                    var x = i % w - j % w
                    var y = i // w - j // w
                    expected = min(expected, x * x + y * y)
            assert_equal(result[i], expected)


def test_distance_wide_intersections_and_transpose() raises:
    # The last horizontal intercept and some vertical costs exceed 2^32.
    # A distant seed can start far past the short axis for one row and
    # remove all earlier sites in another.
    var n = 65539
    var a = List[UInt8](length=3 * n, fill=0)
    var b = List[UInt8](length=3 * n, fill=0)
    var seeds = [0, n - 1, n // 3]
    for j in range(3):
        a[j * n + seeds[j]] = 1
        b[3 * seeds[j] + j] = 255
    var wide = squared_distance_transform(GrayView(ImmSpan(a), n, 3))
    var tall = squared_distance_transform(GrayView(ImmSpan(b), 3, n))
    for i in range(n):
        for j in range(3):
            var expected = Int.max
            for k in range(3):
                var dx = i - seeds[k]
                var dy = j - k
                expected = min(expected, dx * dx + dy * dy)
            assert_equal(wide[j * n + i], expected)
            assert_equal(tall[3 * i + j], expected)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
