"""Inverse mapping, lane tails and statically selected samplers."""

from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    ImageAffine,
    GraySampler,
    GrayView,
    NearestGray,
    BilinearGray,
    RasterError,
    resample_gray,
)


struct _Negative(GraySampler):
    comptime Value = UInt8

    @staticmethod
    def sample(image: GrayView[_], x: Float64, y: Float64) -> Optional[UInt8]:
        return NearestGray.sample(image, x, y)

    @staticmethod
    def byte(value: UInt8) -> UInt8:
        return 255 - value


def test_direction_and_background() raises:
    var data: List[UInt8] = [1, 2, 3, 4, 5, 6]
    var img = GrayView(Span(data), 3, 2)
    var swap = ImageAffine(0, 1, 1, 0, 0, 0)
    var flip = ImageAffine(-1, 0, 0, -1, 2, 1)
    var transposed: List[UInt8] = [1, 4, 2, 5, 3, 6]
    var reversed: List[UInt8] = [6, 5, 4, 3, 2, 1]
    var shifted: List[UInt8] = [93, 1, 2, 93, 4, 5]
    assert_equal(resample_gray(img, swap, 2, 3), transposed)
    assert_equal(resample_gray[NearestGray](img, flip, 3, 2), reversed)
    var shift = ImageAffine.translation(-1, 0)
    assert_equal(
        resample_gray[NearestGray](img, shift, 3, 2, background=93), shifted
    )
    var negative: List[UInt8] = [90, 254, 253, 90, 251, 250]
    assert_equal(
        resample_gray[_Negative, 4](img, shift, 3, 2, background=90), negative
    )
    var copy = resample_gray(img, ImageAffine(), 3, 2)
    assert_equal(copy, data)
    data[0] = 255
    assert_equal(copy[0], 1)


def _compare[
    S: GraySampler
](img: GrayView[_], m: ImageAffine, w: Int, h: Int) raises:
    var expected = List[UInt8]()
    for y in range(h):
        for x in range(w):
            var u, v = m.map(Float64(x), Float64(y))
            var value = S.sample(img, u, v)
            expected.append(S.byte(value.value()) if value else UInt8(73))
    comptime for lanes in [1, 2, 4, 8, 16]:
        assert_equal(
            resample_gray[S, lanes](img, m, w, h, background=73), expected
        )


def test_signed_rows_and_tails() raises:
    var data = List[UInt8]()
    for k in range(600):
        data.append(UInt8((k * 101 + 17) % 256))
    var img = GrayView(Span(data), 37, 13, offset=41 * 12 + 1, stride=-41)
    var maps = List[ImageAffine]()
    maps.append(ImageAffine())
    maps.append(ImageAffine.translation(-3, 4))
    maps.append(ImageAffine.translation(0.5, -0.5))
    maps.append(ImageAffine(0.9, 0.2, -0.5, 1.3, 1.2, -1.7))
    maps.append(ImageAffine(1, 0, 0, 1, -1.0, 0))
    maps.append(ImageAffine(-1, 0, 0, 1, 36, 0))
    maps.append(ImageAffine.scale(0, 0))
    maps.append(ImageAffine.rotation(0.05))
    for w in range(38):
        for m in maps:
            _compare[NearestGray](img, m, w, 15)
            _compare[BilinearGray](img, m, w, 15)


def test_all_translation_fringe_cases() raises:
    for w in [1, 2, 7]:
        var stride = w + 3
        var data = List[UInt8]()
        for k in range(stride * 5):
            data.append(UInt8(k))
        var img = GrayView(
            Span(data), w, 5, offset=4 * stride + 1, stride=-stride
        )
        for dx in range(-12, 10):
            for dy in range(-9, 8):
                var m = ImageAffine.translation(Float64(dx), Float64(dy))
                _compare[NearestGray](img, m, 11, 7)
                _compare[BilinearGray](img, m, 11, 7)
    var data: List[UInt8] = [27, 98]
    var img = GrayView(Span(data), 2, 1)
    for dx in [Float64(1 << 52), -Float64(1 << 52), Float64.max_finite]:
        var m = ImageAffine.translation(dx, 0)
        _compare[NearestGray](img, m, 17, 1)
        _compare[BilinearGray](img, m, 17, 1)


def test_shapes_and_overflow() raises:
    var data: List[UInt8] = [5]
    var empty = GrayView(Span(data), 0, 1)
    var single = GrayView(Span(data), 1, 1)
    var m = ImageAffine.scale(Float64.max_finite, 1)
    assert_equal(
        resample_gray(empty, m, 3, 2, background=7),
        List[UInt8](length=6, fill=7),
    )
    assert_equal(len(resample_gray(single, m, Int.max, 0)), 0)
    with assert_raises(error=RasterError.invalid_shape()):
        _ = resample_gray(single, m, -1, 0)
    with assert_raises(error=RasterError.output_too_large()):
        _ = resample_gray(single, m, Int.max, 2)
    with assert_raises(error=RasterError.output_too_large()):
        _ = resample_gray(single, m, (1 << 53) + 1, 1)
    with assert_raises(error=RasterError.arithmetic_failure()):
        _ = resample_gray(single, m, 3, 1)
    with assert_raises(error=RasterError.arithmetic_failure()):
        _ = resample_gray[BilinearGray, 8](single, m, 17, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
