"""Independent pixel models, exhaustive neighborhoods and exact ties."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.collections import ImmSpan
from datastructures import GrayView, equalize_histogram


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


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
