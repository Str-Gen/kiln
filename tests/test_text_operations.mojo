"""Independent byte transformations and text boundary tests."""

from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    ascii_lower,
    ascii_lower_inplace,
    ascii_upper,
    ascii_upper_inplace,
)


def _case_table(upper: Bool) -> List[UInt8]:
    var table = List[UInt8]()
    for i in range(256):
        table.append(UInt8(i))
    var small = String.ascii_lowercase.as_bytes()
    var large = String.ascii_uppercase.as_bytes()
    for i in range(26):
        if upper:
            table[Int(small[i])] = large[i]
        else:
            table[Int(large[i])] = small[i]
    return table^


def test_ascii_case_full_domain_and_stdlib() raises:
    var input = List[UInt8]()
    for i in range(256):
        input.append(UInt8(i))
    var original = input.copy()
    var lower = ascii_lower(input)
    var upper = ascii_upper(input)
    assert_equal(input, original)
    assert_equal(lower, _case_table(False))
    assert_equal(upper, _case_table(True))
    var text = String(from_utf8=Span(input)[:128])
    assert_equal(String(from_utf8=Span(lower)[:128]), text.lower())
    assert_equal(String(from_utf8=Span(upper)[:128]), text.upper())
    ascii_lower_inplace(upper)
    ascii_upper_inplace(lower)
    assert_equal(upper, _case_table(False))
    assert_equal(lower, _case_table(True))
    assert_equal(input, original)


def test_ascii_case_bytes_guards_and_empty() raises:
    var original: List[UInt8] = [65, 0, 90, 127, 128, 97, 255, 122]
    var expected: List[UInt8] = [65, 0, 122, 127, 128, 97, 255, 122]
    var data = original.copy()
    ascii_lower_inplace(Span(data)[1:7])
    assert_equal(data, expected)
    ascii_upper_inplace(Span(data)[3:3])
    assert_equal(data, expected)
    assert_equal(len(ascii_lower(Span(data)[:0])), 0)
    assert_equal(len(ascii_upper(Span(data)[8:])), 0)
    var mixed = String("CAFÉ\0Straße")
    var bytes = ascii_lower(mixed.as_bytes())
    assert_equal(String(from_utf8=Span(bytes)), "cafÉ\0straße")
    assert_true(mixed == "CAFÉ\0Straße")


def _case_windows[width: Int]() raises:
    var lower = _case_table(False)
    var upper = _case_table(True)
    for pad in range(width):
        var original = List[UInt8](length=pad + 257, fill=65)
        for i in range(256):
            original[pad + i] = UInt8((i * 47 + pad) % 256)
        original[pad + 256] = 122
        for length in range(2 * width + 3):
            var n = length if length < 2 * width + 2 else 256
            var window = Span(original)[pad : pad + n]
            var lo = ascii_lower[width](window)
            var hi = ascii_upper[width](window)
            var a = original.copy()
            var b = original.copy()
            ascii_lower_inplace[width](Span(a)[pad : pad + n])
            ascii_upper_inplace[width](Span(b)[pad : pad + n])
            assert_equal(len(lo), n)
            assert_equal(len(hi), n)
            for i in range(len(original)):
                var value = original[i]
                if pad <= i and i < pad + n:
                    assert_equal(lo[i - pad], lower[Int(value)])
                    assert_equal(hi[i - pad], upper[Int(value)])
                    assert_equal(a[i], lo[i - pad])
                    assert_equal(b[i], hi[i - pad])
                else:
                    assert_equal(a[i], value)
                    assert_equal(b[i], value)


def test_ascii_case_widths_offsets_and_tails() raises:
    comptime for width in [1, 4, 16, simd_width_of[UInt8]()]:
        _case_windows[width]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
