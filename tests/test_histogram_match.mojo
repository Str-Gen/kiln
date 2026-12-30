"""Check nearest occupied cumulative levels without a moving cursor."""

from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    GrayView,
    ImageError,
    IntensityMap,
    histogram_match_map,
    match_histogram,
)


def _model(a: List[UInt8], b: List[UInt8], key: UInt8) -> UInt8:
    var seen = 0
    for v in a:
        seen += Int(v <= key)
    var best = UInt8(255)
    var gap = Int.max
    for value in b:
        var count = 0
        for other in b:
            count += Int(other <= value)
        var d = abs(count * len(a) - seen * len(b))
        if d < gap or (d == gap and value < best):
            best = value
            gap = d
    return best


def _sample(low: Int, mid: Int, high: Int) -> List[UInt8]:
    var values = List[UInt8]()
    for i in range(low + mid + high):
        values.append(UInt8(255 if i < high else 1 if i < high + low else 19))
    return values^


def test_all_short_distributions() raises:
    var samples = List[List[UInt8]]()
    for n in range(1, 7):
        for i in range(n + 1):
            for j in range(n - i + 1):
                samples.append(_sample(i, j, n - i - j))
    for a in samples:
        for b in samples:
            var levels = histogram_match_map(
                GrayView(Span(a), len(a), 1), GrayView(Span(b), len(b), 1)
            )
            for k in [0, 1, 2, 18, 19, 20, 254, 255]:
                assert_equal(levels[UInt8(k)], _model(a, b, UInt8(k)))


def test_ties_and_reuse() raises:
    var a: List[UInt8] = [20, 20, 20, 200]
    var b: List[UInt8] = [240, 2]
    var table = histogram_match_map(
        GrayView(Span(a), 2, 2), GrayView(Span(b), 1, 2)
    )
    a.clear()
    b.clear()
    assert_equal(table[20], UInt8(2))
    var fresh: List[UInt8] = [0, 200, 1, 199, 255]
    var expected: List[UInt8] = [2, 240, 2, 2, 240]
    assert_equal(table.apply[4](GrayView(Span(fresh), 5, 1)), expected)
    assert_equal(IntensityMap().apply[4](GrayView(Span(fresh), 5, 1)), fresh)


def test_bottom_up_rows_guards_and_tails() raises:
    var b: List[UInt8] = [7, 33, 99, 99, 211, 240]
    var target: List[UInt8] = [9, 99, 211, 240, 122, 7, 33, 99, 121]
    var other = GrayView(Span(target), 3, 2, offset=5, stride=-4)
    for w in range(1, 36):
        var pitch = w + 3
        var data = List[UInt8](length=3 * pitch, fill=254)
        var a = List[UInt8]()
        for y in range(3):
            for x in range(w):
                var value = UInt8((17 * x + 29 * y + w) % 256)
                data[1 + (2 - y) * pitch + x] = value
                a.append(value)
        var saved = data.copy()
        var src = GrayView(
            Span(data), w, 3, stride=-pitch, offset=1 + 2 * pitch
        )
        var expected = List[UInt8]()
        for value in a:
            expected.append(_model(a, b, value))
        comptime for width in [1, 2, 4, 8, 16]:
            assert_equal(match_histogram[width](src, other), expected)
            assert_equal(match_histogram[width](src, src), a)
        assert_equal(data, saved)
    var original: List[UInt8] = [9, 99, 211, 240, 122, 7, 33, 99, 121]
    assert_equal(target, original)


def test_empty_and_constant() raises:
    var empty = List[UInt8]()
    var none = GrayView(Span(empty), 0, Int.max)
    var full: List[UInt8] = [9, 7, 255, 1]
    var img = GrayView(Span(full), 4, 1)
    var constant = List[UInt8](length=27, fill=8)
    var view = GrayView(Span(constant), 9, 3)
    assert_equal(match_histogram(view, img), List[UInt8](length=27, fill=255))
    assert_equal(match_histogram(img, view), List[UInt8](length=4, fill=8))
    assert_equal(len(match_histogram(none, none)), 0)
    assert_equal(histogram_match_map(none, img).apply(img), full)
    with assert_raises(error=ImageError.invalid_histogram()):
        _ = match_histogram(img, none)


def test_all_lookup_keys_are_monotone() raises:
    var a = List[UInt8]()
    var b = List[UInt8]()
    for i in range(256):
        a.append(UInt8(255 - i))
        b.append(UInt8(i // 3 * 3))
    var src = GrayView(Span(a), 128, 2)
    var levels = histogram_match_map(src, GrayView(Span(b), 1, 256))
    var outp = levels.apply[16](src)
    for i in range(256):
        if i:
            assert_true(levels[UInt8(i - 1)] <= levels[UInt8(i)])
        assert_equal(outp[255 - i], levels[UInt8(i)])
        assert_equal(Int(levels[UInt8(i)]) % 3, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
