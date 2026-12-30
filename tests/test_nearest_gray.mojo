"""Exact pixel footprints, adjacent binary64 coordinates and signed row pitch."""

from std.testing import TestSuite, assert_equal, assert_true
from std.math import inf, nan, nextafter
from datastructures import GrayView, GraySampler, NearestGray


def _byte[S: GraySampler](v: S.Value) -> UInt8:
    return S.byte(v)


def test_half_steps() raises:
    var data: List[UInt8] = [7, 13, 71]
    var image = GrayView(Span(data), 3, 1)
    for i in range(4):
        var x = Float64(i) - 0.5
        var left = NearestGray.sample(image, nextafter(x, Float64(-2)), 0)
        var center = NearestGray.sample(image, x, 0)
        var right = NearestGray.sample(image, nextafter(x, Float64(4)), 0)
        assert_equal(Bool(left), i > 0)
        assert_equal(Bool(center), i > 0 and i < 3)
        assert_equal(Bool(right), i < 3)
        if left:
            assert_equal(left.value(), data[i - 1])
        if center:
            assert_equal(_byte[NearestGray](center.value()), data[i])
        if right:
            assert_equal(right.value(), data[i])


def test_signed_rows_and_grid() raises:
    for cols in [0, 1, 2, 7, 17]:
        for rows in [0, 1, 2, 5]:
            var stride = cols + 4
            var data = List[UInt8](length=stride * rows + 2, fill=87)
            var img = GrayView(
                Span(data),
                cols,
                rows,
                offset=1 + stride * max(0, rows - 1),
                stride=-stride,
            )
            for y in range(rows):
                for x in range(cols):
                    img[x, y] = UInt8(1 + y * cols + x)
            for i in range(-9, 8 * cols + 9):
                for j in range(-9, 8 * rows + 9):
                    var x = (i + 4) // 8
                    var y = (j + 4) // 8
                    var inside = i > -4 and j > -4 and x < cols and y < rows
                    var s = NearestGray.sample(
                        img, Float64(i) / 8, Float64(j) / 8
                    )
                    assert_equal(Bool(s), inside)
                    if inside:
                        assert_equal(s.value(), UInt8(1 + y * cols + x))


def test_missing_and_copies() raises:
    var data: List[UInt8] = [61, 243]
    var img = GrayView(Span(data), 1, 2)
    var old = NearestGray.sample(img, 0, 0.5)
    img[0, 1] = 7
    assert_equal(old.value(), 243)
    assert_equal(NearestGray.sample(img, 0, 0.5).value(), 7)
    for bad in [
        nan[.float64](),
        inf[.float64](),
        -inf[.float64](),
        Float64.max_finite,
        -Float64.max_finite,
        Float64(Int.max),
    ]:
        assert_true(not NearestGray.sample(img, bad, 0))
        assert_true(not NearestGray.sample(img, 0, bad))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
