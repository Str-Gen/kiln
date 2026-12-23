"""Raster models, guarded storage and checked index arithmetic."""

from std.math import nan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.collections import ImmSpan
from datastructures.interpolation import BilinearGrid
from datastructures import (
    bilinear_resize,
    EdgeMode,
    separable_convolution,
    SummedAreaTable,
    GrayView,
    RasterError,
)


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


def test_summed_area_all_rectangles() raises:
    for w in range(8):
        for h in range(7):
            var pitch = w + 3
            var data = _bytes(2 + h * pitch)
            var original = data.copy()
            var start = 1 + max(h - 1, 0) * pitch
            var view = GrayView(Span(data), w, h, offset=start, stride=-pitch)
            var sums = SummedAreaTable(view)
            var small = SummedAreaTable[.uint16](view)
            var medium = SummedAreaTable[.uint32](view)
            assert_equal(sums.width(), w)
            assert_equal(sums.height(), h)
            assert_equal(data, original)
            data.clear()
            for x in range(w + 1):
                for y in range(h + 1):
                    for width in range(w - x + 1):
                        for height in range(h - y + 1):
                            var expected = 0
                            for row in range(y, y + height):
                                for col in range(x, x + width):
                                    expected += Int(
                                        original[start - pitch * row + col]
                                    )
                            assert_equal(
                                sums.rectangle_sum(x, y, width, height),
                                UInt64(expected),
                            )
                            assert_equal(
                                small.rectangle_sum(x, y, width, height),
                                UInt16(expected),
                            )
                            assert_equal(
                                medium.rectangle_sum(x, y, width, height),
                                UInt32(expected),
                            )
            assert_equal(
                sums.copy().rectangle_sum(0, 0, w, h),
                sums.rectangle_sum(0, 0, w, h),
            )


def test_summed_area_limits_and_overflow() raises:
    var bytes: List[UInt8] = [250, 2, 1, 2]
    var image = GrayView(Span(bytes), 2, 2)
    var exact = SummedAreaTable[.uint8](image)
    assert_equal(exact.rectangle_sum(0, 0, 2, 2), UInt8(255))
    assert_equal(exact.rectangle_sum(1, 1, 1, 1), UInt8(2))
    image[1, 1] = 3
    with assert_raises(error=RasterError.accumulation_overflow(1, 1)):
        _ = SummedAreaTable[.uint8](image)
    image[1, 0] = 6
    with assert_raises(error=RasterError.accumulation_overflow(1, 0)):
        _ = SummedAreaTable[.uint8](image)
    assert_equal(exact.rectangle_sum(0, 0, 2, 2), UInt8(255))
    var column = List[UInt8](length=258, fill=255)
    var vertical = GrayView(Span(column), 1, 258)
    with assert_raises(error=RasterError.accumulation_overflow(0, 257)):
        _ = SummedAreaTable[.uint16](vertical)
    assert_equal(
        SummedAreaTable(vertical).rectangle_sum(0, 0, 1, 258), UInt64(65790)
    )
    with assert_raises(error=RasterError.invalid_shape()):
        _ = exact.rectangle_sum(0, 0, 1, -1)
    for x in [-1, 2, Int.max]:
        with assert_raises(error=RasterError.out_of_bounds()):
            _ = exact.rectangle_sum(x, 0, 1, 1)
    with assert_raises(error=RasterError.out_of_bounds()):
        _ = exact.rectangle_sum(0, 1, 0, Int.max)
    var empty = SummedAreaTable(GrayView(Span(bytes), 0, Int.max))
    assert_equal(empty.rectangle_sum(0, 0, 0, Int.max), UInt64(0))


def _model_index(index: Int, n: Int, edge: EdgeMode) -> Int:
    if 0 <= index and index < n:
        return index
    if edge == EdgeMode.zero:
        return -1
    if edge == EdgeMode.clamp or n == 1:
        return min(max(index, 0), n - 1)
    var i = index
    while i < 0 or i >= n:
        if i < 0:
            i = -i
        else:
            i = 2 * (n - 1) - i
    return i


def test_separable_against_full_kernel() raises:
    for w in range(6):
        for h in range(5):
            var data = _bytes(3 + (w + 3) * h)
            var saved = data.copy()
            var start = 1 + (w + 3) * max(0, h - 1)
            var view = GrayView(Span(data), w, h, offset=start, stride=-w - 3)
            for kx in [1, 2, 3, 7]:
                for ky in [1, 2, 5]:
                    var hx = List[Float64]()
                    var hy = List[Float64]()
                    for i in range(kx):
                        hx.append(Float64(2 * i - 1) / 8)
                    for i in range(ky):
                        hy.append(Float64(3 - i) / 4)
                    for mode in [
                        EdgeMode.zero,
                        EdgeMode.clamp,
                        EdgeMode.reflect,
                    ]:
                        var out_values = separable_convolution(
                            view, hx, hy, edge=mode
                        )
                        assert_equal(len(out_values), w * h)
                        for y in range(h):
                            for x in range(w):
                                var expected = Float64(0)
                                for j in range(ky):
                                    var sy = _model_index(
                                        y + ky // 2 - j, h, mode
                                    )
                                    for i in range(kx):
                                        var sx = _model_index(
                                            x + kx // 2 - i, w, mode
                                        )
                                        if sy >= 0 and sx >= 0:
                                            var sample = saved[
                                                start - sy * (w + 3) + sx
                                            ]
                                            expected += (
                                                Float64(sample) * hx[i] * hy[j]
                                            )
                                assert_equal(out_values[y * w + x], expected)
            assert_equal(data, saved)


def test_separable_rejects_bad_kernels() raises:
    var data: List[UInt8] = [255, 17, 0]
    var view = GrayView(ImmSpan(data), 3, 1)
    var unit: List[Float64] = [1]
    var bad: List[Float64] = [1e308]
    with assert_raises(error=RasterError.invalid_kernel()):
        _ = separable_convolution(view, unit[:0], unit)
    with assert_raises(error=RasterError.invalid_kernel()):
        _ = separable_convolution(view, unit, unit[:0])
    with assert_raises(error=RasterError.arithmetic_failure()):
        _ = separable_convolution(view, bad, unit)
    with assert_raises(error=RasterError.arithmetic_failure()):
        _ = separable_convolution(view, unit, bad)
    bad[0] = nan[.float64]()
    with assert_raises(error=RasterError.invalid_kernel()):
        _ = separable_convolution(view, unit, bad)
    assert_equal(data[0], UInt8(255))


def _tent_weight(i: Int, src: Int, dst: Int, p: Int) -> Int:
    # Linear basis evaluated at the clamped point, in units of 1/(2*dst).
    var pos = min((src - 1) * 2 * dst, max(0, (2 * i + 1) * src - dst))
    return max(0, 2 * dst - abs(pos - 2 * p * dst))


def test_resize_direct_tents() raises:
    for w in range(1, 6):
        for h in range(1, 5):
            var pitch = w + 7
            var data = _bytes(3 + pitch * h)
            var saved = data.copy()
            var start = 1 + (h - 1) * pitch
            var src = GrayView(Span(data), w, h, offset=start, stride=-pitch)
            for dx in range(1, 9):
                for dy in range(1, 8):
                    var dst = bilinear_resize(src, dx, dy)
                    assert_equal(len(dst), dx * dy)
                    for y in range(dy):
                        for x in range(dx):
                            var total = 0
                            var weights = 0
                            for row in range(h):
                                for col in range(w):
                                    var value = Int(
                                        saved[start + col - row * pitch]
                                    )
                                    var weight = _tent_weight(
                                        x, w, dx, col
                                    ) * _tent_weight(y, h, dy, row)
                                    total += weight * value
                                    weights += weight
                            assert_equal(weights, 4 * dx * dy)
                            assert_equal(
                                dst[y * dx + x],
                                UInt8((total + weights // 2) // weights),
                            )
            assert_equal(data, saved)


def test_resize_ramp_and_grid() raises:
    var pixels = List[UInt8]()
    var values = List[Float64]()
    for row in range(3):
        for col in range(4):
            pixels.append(UInt8(7 + 3 * col + 11 * row))
            values.append(Float64(7 + 3 * col + 11 * row))
    var grid = BilinearGrid(values, 3, 4)
    var image = GrayView(ImmSpan(pixels), 4, 3)
    for w in [1, 2, 4, 8, 16]:
        for h in [1, 2, 4, 8]:
            var y = bilinear_resize(image, w, h)
            for i in range(w):
                for j in range(h):
                    var a = min(
                        Float64(3),
                        max(
                            Float64(0),
                            (Float64(i) + 0.5) * 4 / Float64(w) - 0.5,
                        ),
                    )
                    var b = min(
                        Float64(2),
                        max(
                            Float64(0),
                            (Float64(j) + 0.5) * 3 / Float64(h) - 0.5,
                        ),
                    )
                    var value = Float64(7) + 3 * a + 11 * b
                    assert_equal(grid.value(a, b), value)
                    assert_equal(y[i + j * w], UInt8(Int(value + 0.5)))
    var tie: List[UInt8] = [0, 255]
    var line = GrayView(ImmSpan(tie), 2, 1)
    var result: List[UInt8] = [0, 64, 191, 255]
    assert_equal(bilinear_resize(line, 4, 1), result)
    assert_equal(bilinear_resize(line, 1, 1)[0], UInt8(128))
    var corner: List[UInt8] = [0, 1, 0, 0]
    var small = GrayView(ImmSpan(corner), 2, 2)
    assert_equal(bilinear_resize(small, 1, 1)[0], UInt8(0))


def test_resize_rejections_and_empty() raises:
    var data = _bytes(1)
    var src = GrayView(Span(data), 1, 1)
    var none = GrayView(Span(data), 0, 1)
    with assert_raises(error=RasterError.invalid_shape()):
        _ = bilinear_resize(src, -1, 0)
    with assert_raises(error=RasterError.invalid_shape()):
        _ = bilinear_resize(none, 1, 2)
    with assert_raises(error=RasterError.output_too_large()):
        _ = bilinear_resize(src, Int.max, 2)
    assert_equal(len(bilinear_resize(src, Int.max, 0)), 0)
    assert_equal(len(bilinear_resize(none, 0, Int.max)), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
