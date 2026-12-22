"""Independent byte transformations and text boundary tests."""

from std.collections import ImmSpan
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures.text_operations import _ascii_edge, _join_length
from datastructures import (
    KMPMatcher,
    KMPPattern,
    KMPError,
    TextError,
    join_bytes,
    ascii_starts_with_ignore_case,
    ascii_ends_with_ignore_case,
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


def _bits(n: Int, code: Int) -> List[UInt8]:
    var bits = List[UInt8]()
    for i in range(n):
        bits.append(UInt8((code >> i) & 1))
    return bits^


def _naive(text: List[UInt8], pattern: List[UInt8]) -> List[Int]:
    var hits = List[Int]()
    for i in range(len(text) - len(pattern) + 1):
        var same = True
        for j in range(len(pattern)):
            if text[i + j] != pattern[j]:
                same = False
                break
        if same:
            hits.append(i)
    return hits^


def test_kmp_every_binary_chunk_partition() raises:
    var count = 0
    for m in range(5):
        for p in range(1 << m):
            var pattern = _bits(m, p)
            var compiled = KMPPattern[UInt8](pattern)
            var matcher = KMPMatcher[UInt8](compiled.copy())
            for n in range(8):
                for code in range(1 << n):
                    var text = _bits(n, code)
                    var expected = _naive(text, pattern)
                    assert_equal(compiled.find_all(text), expected)
                    for mask in range(1 << max(0, n - 1)):
                        count += 1
                        matcher.reset()
                        var hits = List[Int]()
                        var begin = 0
                        for i in range(1, n):
                            if mask & (1 << (i - 1)):
                                hits.extend(matcher.feed(Span(text)[begin:i]))
                                assert_equal(matcher.consumed(), i)
                                assert_equal(
                                    len(matcher.feed(Span(text)[:0])), 0
                                )
                                begin = i
                        hits.extend(matcher.feed(Span(text)[begin:]))
                        assert_equal(len(matcher.feed(Span(text)[n:])), 0)
                        assert_equal(hits, expected)
                        assert_equal(matcher.consumed(), n)
    assert_equal(count, 338613)


def test_kmp_periodic_and_stdlib_bytes() raises:
    var corpus = String("ééé\0éé") + String("a") * 8193 + "b"
    var needles: List[String] = [
        "éé",
        "é\0é",
        "aaaa",
        String("a") * 4096 + "b",
        "c",
    ]
    for pattern in needles:
        var expected = List[Int]()
        var start = 0
        while True:
            var found = corpus.find(pattern, start)
            if not found:
                break
            expected.append(found.value())
            start = found.value() + 1
        var matcher = KMPMatcher[UInt8](pattern.as_bytes())
        var offsets = List[Int]()
        for i in range(corpus.byte_length()):
            offsets.extend(matcher.feed(corpus.as_bytes()[i : i + 1]))
        assert_equal(offsets, expected)


def test_kmp_copy_reset_empty_and_overflow() raises:
    var pattern = [2, 1, 2]
    var matcher = KMPMatcher[Int](pattern)
    _ = matcher.feed(Span(pattern)[:2])
    var left = matcher.copy()
    pattern[0] = 9
    assert_equal(left.feed(Span(pattern)[1:]), List[Int]())
    assert_equal(matcher.feed(Span(pattern)[2:]), [0])
    var right = matcher^
    assert_equal(right.feed(Span(pattern)[1:]), [2])
    right._consumed = Int.max - 1
    with assert_raises(error=KMPError.offset_overflow):
        _ = right.feed(pattern)
    assert_equal(right.consumed(), Int.max - 1)
    assert_equal(len(right.feed(Span(pattern)[1:2])), 0)
    assert_equal(right.consumed(), Int.max)
    with assert_raises(error=KMPError.offset_overflow):
        _ = right.feed(Span(pattern)[2:])
    assert_equal(len(right.feed(Span(pattern)[:0])), 0)
    right.reset()
    assert_equal(right.consumed(), 0)
    assert_equal(len(right.feed(Span(pattern)[1:])), 0)

    var empty = KMPMatcher[Int](Span(pattern)[:0])
    assert_equal(empty.feed(Span(pattern)[:0]), [0])
    assert_equal(empty.feed(pattern), [1, 2, 3])
    empty.reset()
    assert_equal(empty.feed(pattern), [0, 1, 2, 3])


def test_edges_every_byte_pair_and_empty() raises:
    var data: List[UInt8] = [0]
    var part: List[UInt8] = [0]
    var lower = _case_table(False)
    for i in range(256):
        data[0] = UInt8(i)
        for j in range(256):
            part[0] = UInt8(j)
            var same = lower[i] == lower[j]
            assert_equal(ascii_starts_with_ignore_case(data, part), same)
            assert_equal(ascii_ends_with_ignore_case(data, part), same)
    var empty = Span(data)[1:]
    assert_true(ascii_starts_with_ignore_case(empty, empty))
    assert_true(ascii_ends_with_ignore_case(empty, empty))
    assert_true(ascii_starts_with_ignore_case(data, empty))
    assert_true(ascii_ends_with_ignore_case(data, empty))
    assert_equal(_ascii_edge[True](empty, part), (False, 0))
    assert_equal(_ascii_edge[False](empty, part), (False, 0))


def test_edges_all_cuts_and_inspection() raises:
    var text = String("heAd\0TAGzHEAD\0tagZ-End")
    var other = String("HEAd\0TaGz-End")
    for start in range(other.byte_length() + 1):
        for stop in range(start, other.byte_length() + 1):
            var bytes = other.as_bytes()[start:stop]
            var folded = String(from_utf8=Span(ascii_lower(bytes)))
            assert_equal(
                ascii_starts_with_ignore_case(text.as_bytes(), bytes),
                text.lower().startswith(folded),
            )
            assert_equal(
                ascii_ends_with_ignore_case(text.as_bytes(), bytes),
                text.lower().endswith(folded),
            )
    var data = List[UInt8](length=259, fill=65)
    data[0] = 128
    data[258] = 255
    for cut in range(258):
        var part = List[UInt8](length=cut, fill=97)
        var prefix = Span(data)[1:]
        var suffix = Span(data)[:258]
        assert_equal(_ascii_edge[False](prefix, part), (True, cut))
        assert_equal(_ascii_edge[True](suffix, part), (True, cut))
        for i in range(cut):
            part[i] = 0
            assert_equal(_ascii_edge[False](prefix, part), (False, i + 1))
            assert_equal(_ascii_edge[True](suffix, part), (False, i + 1))
            part[i] = 97


def _edge_width[width: Int]() raises:
    for pad in range(width):
        var source = List[UInt8](length=3 * width + 5, fill=210)
        var part = List[UInt8](length=3 * width + 5, fill=211)
        var other = width - pad
        for i in range(2 * width + 2):
            var c = (i * 47 + pad) % 256
            source[pad + i] = UInt8(c)
            part[other + i] = UInt8(c + 32 if 65 <= c and c <= 90 else c)
        for n in range(2 * width + 2):
            var pre = Span(source)[pad : pad + n + 1]
            var end = Span(source)[: pad + n]
            var key = Span(part)[other : other + n]
            assert_true(ascii_starts_with_ignore_case[width](pre, key))
            assert_true(ascii_ends_with_ignore_case[width](end, key))
            assert_true(ascii_ends_with_ignore_case[width](end, end[pad:]))
            for i in range(n):
                key[i] ^= 128
                var count = ((i // width) + 1) * width if i < (
                    n // width
                ) * width else i + 1
                assert_equal(_ascii_edge[True, width](end, key), (False, count))
                assert_equal(
                    _ascii_edge[False, width](pre, key), (False, count)
                )
                key[i] ^= 128


def test_edges_block_and_tail() raises:
    comptime for width in [1, 4, 16, simd_width_of[UInt8]()]:
        _edge_width[width]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
