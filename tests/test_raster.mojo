"""Raster models, guarded storage and checked index arithmetic."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.collections import ImmSpan
from datastructures import GrayView, RasterError


def _bytes(n: Int) -> List[UInt8]:
    var data = List[UInt8](capacity=n)
    for i in range(n):
        data.append(UInt8((17 * i + 5) % 251))
    return data^


def _check_rows(
    data: ImmSpan[UInt8, _], width: Int, height: Int, pitch: Int, offset: Int
) raises:
    var view = GrayView(data, width, height, stride=pitch, offset=offset)
    var it = view.rows()
    var copy = it.copy()
    assert_equal(len(it), height)
    for y in range(height):
        var row = it.__next__()
        assert_equal(len(row), width)
        assert_equal(len(it), height - 1 - y)
        assert_equal(len(copy), height)
        for x in range(width):
            assert_equal(row[x], data[offset + y * pitch + x])
    with assert_raises[StopIteration]():
        _ = it.__next__()


def test_gray_windows_padded_and_reversed() raises:
    for w in range(7):
        for h in range(6):
            for pad in [0, 1, 7]:
                for sign in [-1, 1]:
                    var pitch = (w + pad) * sign
                    var offset = 3
                    if h and sign < 0:
                        offset += (h - 1) * (w + pad)
                    var pixels = _bytes(7 + h * (w + pad))
                    var expected = pixels.copy()
                    _check_rows(pixels, w, h, pitch, offset)
                    var view = GrayView(
                        Span(pixels), w, h, stride=pitch, offset=offset
                    )
                    assert_equal(view.width(), w)
                    assert_equal(view.height(), h)
                    assert_equal(view.stride(), pitch if w and h > 1 else 0)
                    for x in range(w + 1):
                        for y in range(h + 1):
                            var rest = view.window(x, y, w - x, h - y)
                            for width in range(w - x + 1):
                                for height in range(h - y + 1):
                                    var clipped = rest.window(
                                        0, 0, width, height
                                    )
                                    assert_equal(clipped.width(), width)
                                    assert_equal(clipped.height(), height)
                                    var rows = 0
                                    for row in clipped.rows():
                                        assert_equal(len(row), width)
                                        for i in range(width):
                                            var index = (
                                                offset
                                                + (y + rows) * pitch
                                                + x
                                                + i
                                            )
                                            assert_equal(
                                                row[i], expected[index]
                                            )
                                            assert_equal(
                                                clipped[i, rows],
                                                expected[index],
                                            )
                                        rows += 1
                                    assert_equal(rows, height)
                    if w and h:
                        var sub = view.window(
                            w // 2, h // 2, w - w // 2, h - h // 2
                        )
                        for row in sub.rows():
                            row[0] = 255
                        for j in range(h // 2, h):
                            expected[offset + j * pitch + w // 2] = 255
                        sub[0, 0] = 254
                        expected[offset + (h // 2) * pitch + w // 2] = 254
                        assert_equal(view.row(h // 2)[w // 2], UInt8(254))
                    assert_equal(pixels, expected)


def test_gray_view_bounds_and_empty_axes() raises:
    var data = _bytes(9)
    var saved = data.copy()
    var span = Span(data)
    for bad in [-1, Int.min]:
        with assert_raises(error=RasterError.invalid_shape()):
            _ = GrayView(span, bad, 0)
        with assert_raises(error=RasterError.invalid_shape()):
            _ = GrayView(span, 0, bad)
    for offset in [-1, 10, Int.max]:
        with assert_raises(error=RasterError.storage_bounds()):
            _ = GrayView(span, 0, 0, offset=offset)
    for pitch in [-1, 0, 1]:
        with assert_raises(error=RasterError.overlapping_rows()):
            _ = GrayView(span, 2, 2, stride=pitch, offset=2)
    for pitch in [Int.max, Int.min]:
        with assert_raises(error=RasterError.storage_bounds()):
            _ = GrayView(span, 2, 2, stride=pitch, offset=1)
    with assert_raises(error=RasterError.storage_bounds()):
        _ = GrayView(span, 3, 3, offset=1)
    var view = GrayView(span, 3, 3)
    assert_equal(view.stride(), 3)
    for i in [-1, 3, Int.max]:
        with assert_raises(error=RasterError.out_of_bounds()):
            _ = view.row(i)
        with assert_raises(error=RasterError.out_of_bounds()):
            _ = view[i, 0]
        with assert_raises(error=RasterError.out_of_bounds()):
            _ = view[0, i]
        with assert_raises(error=RasterError.out_of_bounds()):
            _ = view.window(i, 0, 1, 1)
    with assert_raises(error=RasterError.out_of_bounds()):
        _ = view.window(1, 0, Int.max, 1)
    with assert_raises(error=RasterError.out_of_bounds()):
        _ = view.window(0, 2, 0, 2)
    with assert_raises(error=RasterError.invalid_shape()):
        _ = view.window(0, 0, -1, 0)
    var empty = GrayView(span, 0, Int.max, stride=Int.min, offset=9)
    assert_equal(len(empty.row(Int.max - 1)), 0)
    var wide = GrayView(span, Int.max, 0, offset=9)
    assert_equal(len(wide.rows()), 0)
    assert_equal(data, saved)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
