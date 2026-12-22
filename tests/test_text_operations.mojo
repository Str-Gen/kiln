"""Independent byte transformations and text boundary tests."""

from std.collections import ImmSpan
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures.text_operations import _join_length
from datastructures import (
    TextError,
    join_bytes,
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


def _join_model(fields: List[List[UInt8]], separator: List[UInt8]) raises:
    var expected = List[UInt8]()
    for i in range(len(fields)):
        if i:
            for x in separator:
                expected.append(x)
        for j in range(len(fields[i])):
            expected.append(fields[i][j])
    var actual = join_bytes(fields, separator)
    assert_equal(actual, expected)
    assert_equal(actual.capacity(), len(expected))


def test_join_bytes_exhaustive_fields_and_separators() raises:
    var count = 1
    for n in range(7):
        for code in range(count):
            var fields = List[List[UInt8]]()
            var v = code
            for _ in range(n):
                if v % 3 == 0:
                    fields.append(List[UInt8]())
                elif v % 3 == 1:
                    fields.append([0])
                else:
                    fields.append([255, 0, 65])
                v //= 3
            _join_model(fields, [])
            _join_model(fields, [0])
            _join_model(fields, [255, 45, 0])
        count *= 3
    var many = List[List[UInt8]]()
    for _ in range(17):
        many.append(List[UInt8]())
    _join_model(many, List[UInt8](length=65539, fill=127))


def _join_slices(data: ImmSpan[UInt8, _]) raises:
    var fields = List[ImmSpan[UInt8, data.origin]]()
    fields.append(data[1:4])
    fields.append(data[2:2])
    fields.append(data[:2])
    var output = join_bytes(fields, data[2:4])
    assert_equal(output, [2, 3, 4, 3, 4, 3, 4, 1, 2])
    output[0] = 9
    assert_equal(data[1], 2)


def test_join_bytes_aliased_slices_and_utf8() raises:
    var source: List[UInt8] = [1, 2, 3, 4]
    _join_slices(source)
    var words: List[String] = ["", "café", "a\0b", "", "東京", ""]
    var fields = List[List[UInt8]]()
    for i in range(len(words)):
        var part = List[UInt8]()
        part.extend(words[i].as_bytes())
        fields.append(part^)
    for sep in ["", "/", "\0", "🙂"]:
        var delimiter = String(sep)
        var result = join_bytes(fields, delimiter.as_bytes())
        assert_equal(
            String(from_utf8=Span(result)), delimiter.join(Span(words))
        )


def test_join_size_overflow_before_allocation() raises:
    assert_equal(_join_length(0, Int.max, lambda i: 0), 0)
    assert_equal(_join_length(1, Int.max, lambda i: Int.max), Int.max)
    assert_equal(_join_length(2, Int.max, lambda i: 0), Int.max)
    assert_equal(_join_length(3, Int.max // 2, lambda i: Int(i == 1)), Int.max)
    with assert_raises(error=TextError.size_overflow):
        _ = _join_length(3, Int.max // 2 + 1, lambda i: 0)
    with assert_raises(error=TextError.size_overflow):
        _ = _join_length(2, Int.max, lambda i: 1)
    with assert_raises(error=TextError.size_overflow):
        _ = _join_length(2, 0, lambda i: Int.max if i == 0 else 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
