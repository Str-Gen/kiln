"""Rectangular opening on clipped signed-stride views."""

from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import GrayView, ImageError, gray_opening
from morphology_model import extreme, pixels, padded, view


def test_opening() raises:
    for w in [1, 2, 7, 17]:
        for h in [1, 3, 6]:
            var a = pixels(w, h)
            var buf = padded(a, w, h)
            var im = view(buf, w, h)
            for k in [1, 2, 3, 6, 19]:
                for l in [1, 2, 5, 8]:
                    var b = gray_opening(im, k, l)
                    assert_equal(
                        b,
                        extreme[True](
                            extreme[False](a, w, h, k, l), w, h, k, l
                        ),
                    )
                    assert_equal(
                        b, gray_opening(GrayView(ImmSpan(b), w, h), k, l)
                    )
                    for i in range(len(a)):
                        assert_true(b[i] <= a[i])
            assert_equal(buf, padded(a, w, h))


def test_empty_and_huge() raises:
    var a = List[UInt8]()
    var im = GrayView(ImmSpan(a), 0, Int.max)
    assert_equal(len(gray_opening(im, 1, 1)), 0)
    with assert_raises(error=ImageError.invalid_window()):
        _ = gray_opening(im, 0, 1)
    var x: List[UInt8] = [3, 1, 8]
    var expected: List[UInt8] = [1, 1, 1]
    assert_equal(gray_opening(GrayView(ImmSpan(x), 3, 1), Int.max, 2), expected)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
