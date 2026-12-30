"""Full map grid and independent nearest-center searches for local equalization."""

from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    GrayView,
    ImageError,
    IntensityMap,
    equalize_clipped,
    clipped_histogram_map,
    equalize_adaptive,
)


def _weights(c: List[Int], p: Int) -> Tuple[Int, Int, Int, Int]:
    var a = 0
    var b = len(c) - 1
    for i in range(len(c)):
        if c[i] <= 2 * p:
            a = i
    for i in range(len(c)):
        if c[i] >= 2 * p:
            b = i
            break
    if a == b:
        return (a, b, 1, 0)
    return (a, b, c[b] - 2 * p, 2 * p - c[a])


def _grid(image: GrayView[_], tw: Int, th: Int, f: Int) raises -> List[UInt8]:
    var cx = List[Int]()
    var cy = List[Int]()
    var maps = List[IntensityMap]()
    for x in range(0, image.width(), tw):
        cx.append(x + min(image.width(), x + tw) - 1)
    for y in range(0, image.height(), th):
        cy.append(y + min(image.height(), y + th) - 1)
        for x in range(0, image.width(), tw):
            var tile = image.window(
                x, y, min(tw, image.width() - x), min(th, image.height() - y)
            )
            maps.append(clipped_histogram_map(tile, f))
    var outp = List[UInt8]()
    for y in range(image.height()):
        var (t, b, up, down) = _weights(cy, y)
        for x in range(image.width()):
            var (l, r, left, right) = _weights(cx, x)
            var key = image[x, y]
            var sum = left * up * Int(maps[t * len(cx) + l][key])
            sum += right * up * Int(maps[t * len(cx) + r][key])
            sum += left * down * Int(maps[b * len(cx) + l][key])
            sum += right * down * Int(maps[b * len(cx) + r][key])
            outp.append(UInt8(sum // ((left + right) * (up + down))))
    return outp^


def test_partial_edges_signed_strides_and_tails() raises:
    for w in [1, 2, 3, 4, 7, 9, 16, 19, 33, 66]:
        var pitch = w + 3
        var h = 7
        var data = List[UInt8](length=pitch * h, fill=248)
        for y in range(h):
            for x in range(w):
                data[1 + (h - 1 - y) * pitch + x] = UInt8(
                    (x * 43 + y * 19 + x * y * 3) % 211
                )
        var saved = data.copy()
        var src = GrayView(
            Span(data), w, h, offset=1 + (h - 1) * pitch, stride=-pitch
        )
        for tw in [1, 2, 5, 16, 33, 95]:
            for th in [1, 2, 3, 4, 7, 10]:
                var f = 1 if (tw + th) % 3 == 0 else 256
                var expected = _grid(src, tw, th, f)
                comptime for width in [1, 2, 4, 8, 16]:
                    assert_equal(
                        equalize_adaptive[width](src, tw, th, f), expected
                    )
        assert_equal(data, saved)


def test_one_tile_and_constant_images() raises:
    var data = List[UInt8](length=35 * 17, fill=91)
    var src = GrayView(Span(data), 35, 17)
    for factor in [1, 2, 13, 256]:
        var expected = equalize_clipped(src, factor)
        for step in [1, 2, 8, 13, 17, 18, 35, Int.max]:
            assert_equal(
                equalize_adaptive[8](src, step, step, factor), expected
            )
        for v in expected:
            assert_equal(v, expected[0])
    data[2] = 220
    data[34] = 0
    for factor in [1, 4, 256]:
        assert_equal(
            equalize_adaptive(src, Int.max, Int.max, factor),
            equalize_clipped(src, factor),
        )
        assert_equal(
            equalize_adaptive[8](src, Int.max, 8, factor),
            _grid(src, 35, 8, factor),
        )
        assert_equal(
            equalize_adaptive[8](src, 9, Int.max, factor),
            _grid(src, 9, 17, factor),
        )


def test_blend_once_at_true_centers() raises:
    # Each tile is constant. Its own level maps to 255. Lower inputs map
    # to zero. The first tile's inner corner uses two weights of 3/4.
    var scene: List[UInt8] = [1, 1, 2, 2, 1, 1, 2, 2, 3, 3, 4, 4, 3, 3, 4, 4]
    var src = GrayView(Span(scene), 4, 4)
    var outp = equalize_adaptive[2](src, 2, 2, 256)
    assert_equal(outp[5], UInt8(255 * 9 // 16))
    assert_equal(outp[6], UInt8(255 * 3 // 4))
    assert_equal(outp[0], UInt8(255))
    assert_equal(outp[15], UInt8(255))
    assert_equal(outp, _grid(src, 2, 2, 256))


def test_wide_product_never_wraps() raises:
    # 255*(2*2053)^2 exceeds UInt32.max. The center square needs promotion.
    var step = 2053
    var w = 2 * step
    var data = List[UInt8](length=w * w, fill=22)
    for y in range(step):
        for x in range(step):
            data[y * w + x] = 11
    var src = GrayView(Span(data), w, w)
    var outp = equalize_adaptive[8](src, step, step, 256)
    for y in [0, step // 2, step - 1, step, w - 1]:
        for x in [0, step // 2, step - 1, step, w - 1]:
            var top = min(w, 3 * step - 1 - 2 * y)
            var left = min(w, 3 * step - 1 - 2 * x)
            var expected = (
                255 * top * left // (w * w) if x < step and y < step else 255
            )
            assert_equal(Int(outp[y * w + x]), expected)


def test_empty_and_invalid_order_of_validation() raises:
    var data = List[UInt8]()
    var empty = GrayView(Span(data), 0, Int.max)
    var z = GrayView(Span(data), Int.max, 0)
    assert_equal(len(equalize_adaptive(empty, 1, 1, 1)), 0)
    assert_equal(len(equalize_adaptive(z, 1, 1, 1)), 0)
    for step in [0, -1, Int.min]:
        with assert_raises(error=ImageError.invalid_window()):
            _ = equalize_adaptive(empty, step, 1, 0)
        with assert_raises(error=ImageError.invalid_window()):
            _ = equalize_adaptive(empty, 1, step, 1)
    with assert_raises(error=ImageError.invalid_histogram()):
        _ = equalize_adaptive(z, 1, 1, 257)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
