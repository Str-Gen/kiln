"""Independent byte models for URI encodings, components and delimiters."""

from std.collections import Array, ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    PathSegment,
    PathSegments,
    QueryPairs,
    URLError,
    percent_decode,
    percent_encode,
)


def _reference_encode(input: ImmSpan[UInt8, _], alphabet: StringSpan) -> String:
    var result = String()
    for c in input:
        var safe = False
        for candidate in alphabet.as_bytes():
            if c == candidate:
                safe = True
                break
        if safe:
            result.write(chr(Int(c)))
        else:
            result.write("%")
            if c < 16:
                result.write("0")
            result.write(hex(c, prefix="").upper())
    return result^


def test_percent_every_byte_and_literal_plus() raises:
    var all_bytes = List[UInt8]()
    for i in range(256):
        all_bytes.append(UInt8(i))
    var unreserved = String(
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
    )
    assert_equal(
        percent_encode(all_bytes), percent_encode(all_bytes, allowed=unreserved)
    )
    for alphabet in [
        unreserved.copy(),
        String(""),
        String("+/:@aAa"),
        String("0123456789"),
    ]:
        var encoded = percent_encode(all_bytes, allowed=alphabet)
        assert_equal(
            String(from_utf8=Span(encoded)),
            _reference_encode(all_bytes, alphabet),
        )
        assert_equal(percent_decode(encoded), all_bytes)
        for i in range(256):
            var data = Span(all_bytes)[i : i + 1]
            var single = percent_encode(data, allowed=alphabet)
            assert_equal(
                String(from_utf8=Span(single)),
                _reference_encode(data, alphabet),
            )
            assert_equal(Span(percent_decode(single)) == data, True)
    var input = String("a+b c%/😀")
    var expected = String("a%2Bb%20c%25%2F%F0%9F%98%80")
    var output = percent_encode(input.as_bytes())
    assert_equal(Span(output) == expected.as_bytes(), True)
    var decoded = percent_decode(StringSpan("+%20%2b+%2520").as_bytes())
    assert_equal(String(from_utf8=Span(decoded)), "+ ++%20")
    var binary: List[UInt8] = [255, 0, 43]
    assert_equal(percent_decode(binary), binary)
    var empty = List[UInt8]()
    assert_equal(percent_decode(empty), empty)
    assert_equal(percent_encode(empty), empty)
    for alphabet in ["x%", "x ", "x\x7f", "xé", "x\0"]:
        with assert_raises(error=URLError.invalid_alphabet(1)):
            _ = percent_encode(empty, allowed=alphabet)


def _digit_value(c: Int) -> Int:
    for i in range(16):
        if c == Int(StringSpan("0123456789abcdef").as_bytes()[i]) or c == Int(
            StringSpan("0123456789ABCDEF").as_bytes()[i]
        ):
            return i
    return -1


def test_percent_all_hex_pairs_and_truncations() raises:
    var raw = Array[UInt8, 5](fill=37)
    raw[0] = 97
    raw[1] = 43
    with assert_raises(error=URLError.incomplete_escape(2)):
        _ = percent_decode(Span(raw)[:3])
    for i in range(256):
        raw[3] = UInt8(i)
        var a = _digit_value(i)
        if a < 0:
            with assert_raises(error=URLError.invalid_escape(3)):
                _ = percent_decode(Span(raw)[:4])
        else:
            with assert_raises(error=URLError.incomplete_escape(2)):
                _ = percent_decode(Span(raw)[:4])
        for j in range(256):
            raw[4] = UInt8(j)
            var b = _digit_value(j)
            if a < 0 or b < 0:
                var failed = False
                try:
                    _ = percent_decode(Span(raw))
                except err:
                    failed = True
                    assert_equal(
                        err, URLError.invalid_escape(3 if a < 0 else 4)
                    )
                assert_equal(failed, True)
            else:
                var got = percent_decode(Span(raw))
                assert_equal(len(got), 3)
                assert_equal(got[0], 97)
                assert_equal(got[1], 43)
                assert_equal(Int(got[2]), 16 * a + b)
                var hex_pair = String(from_utf8=Span(raw)[3:])
                assert_equal(Int(got[2]), atol(hex_pair, 16))


def test_percent_guarded_random_windows() raises:
    var state = UInt64(20261222)
    for n in range(258):
        var bytes = List[UInt8](length=n + 9, fill=239)
        var off = n % 8 + 1
        for i in range(n):
            state = state * 6364136223846793005 + 1442695040888963407
            bytes[off + i] = UInt8(state >> 56)
        var before = bytes.copy()
        var window = Span(bytes)[off : off + n]
        var encoded = percent_encode(window, allowed="AB:~!+")
        var decoded = percent_decode(encoded)
        assert_equal(Span(decoded) == window, True)
        assert_equal(bytes, before)


def _check_query(text: StringSpan) raises:
    var fields = text.split("&")
    var data = text.as_bytes()
    var query = QueryPairs(data)
    var size = len(fields) if len(data) else 0
    assert_equal(len(query), size)
    var index = 0
    var offset = 0
    for pair in query:
        var parts = fields[index].split("=", 1)
        assert_equal(pair.start, offset)
        assert_equal(pair.end, offset + fields[index].byte_length())
        assert_equal(pair.key == parts[0].as_bytes(), True)
        assert_equal(pair.has_value, len(parts) == 2)
        if pair.has_value:
            assert_equal(pair.value == parts[1].as_bytes(), True)
        else:
            assert_equal(len(pair.value), 0)
        if len(pair.key):
            assert_equal(
                pair.key.unsafe_ptr() == data[pair.start :].unsafe_ptr(), True
            )
        if len(pair.value):
            assert_equal(
                pair.value.unsafe_ptr()
                == data[pair.end - len(pair.value) :].unsafe_ptr(),
                True,
            )
        offset = pair.end + 1
        index += 1
    assert_equal(index, size)
    assert_equal(len(query), size)
    var cursor = query.copy()
    for i in range(size):
        var pair = cursor.__next__()
        assert_equal(len(cursor), size - i - 1)
        assert_equal(pair.end - pair.start, fields[i].byte_length())
    with assert_raises():
        _ = cursor.__next__()


def test_query_pairs_order_presence_and_slices() raises:
    for s in [
        "",
        "?",
        "&",
        "=",
        "&&",
        "=&",
        "a=&&a&b=2&a=3&",
        "a=b=c&b&&=4",
        "a%26b=x%3Dy+&x=?q/path&%00=%ff",
        "-._~!$'()*+,;:@/?",
        ";;;==",
    ]:
        _check_query(s)
    var input = String("XYa%26b=x%3Dy+&x&x=&ZZ")
    var query = QueryPairs(input.as_bytes()[2 : input.byte_length() - 2])
    var first = query.__next__()
    var second = query.__next__()
    var third = query.__next__()
    var fourth = query.__next__()
    var key = percent_decode(first.key)
    var value = percent_decode(first.value)
    assert_equal(String(from_utf8=Span(key)), "a&b")
    assert_equal(String(from_utf8=Span(value)), "x=y+")
    assert_equal(second.has_value, False)
    assert_equal(third.has_value, True)
    assert_equal(len(third.value), 0)
    assert_equal(fourth.has_value, False)
    assert_equal(len(fourth.key), 0)
    assert_equal(len(query), 0)


def test_query_pairs_exhaustive_delimiters() raises:
    var alphabet = StringSpan("a&=+").as_bytes()
    for n in range(8):
        for code in range(1 << (2 * n)):
            var raw = List[UInt8]()
            for i in range(n):
                raw.append(alphabet[(code >> (2 * i)) & 3])
            var s = String(from_utf8=Span(raw))
            _check_query(s)


def test_query_validation_before_iteration() raises:
    for c in [
        0,
        32,
        34,
        35,
        60,
        62,
        91,
        92,
        93,
        94,
        96,
        123,
        124,
        125,
        127,
        128,
        255,
    ]:
        var bytes: List[UInt8] = [97, 61, 98, 38, UInt8(c)]
        with assert_raises(error=URLError.invalid_character(4)):
            _ = QueryPairs(Span(bytes))
    with assert_raises(error=URLError.invalid_escape(6)):
        _ = QueryPairs(StringSpan("a=b&%2x").as_bytes())
    with assert_raises(error=URLError.incomplete_escape(5)):
        _ = QueryPairs(StringSpan("a=b&x%2").as_bytes())
    var many = String("a&") * 65535
    var pairs = QueryPairs(many.as_bytes())
    assert_equal(len(pairs), 65536)
    var count = 0
    for pair in pairs:
        assert_equal(pair.start, count * 2)
        count += 1
    assert_equal(count, 65536)


def _check_path(text: StringSpan) raises:
    var fields = text.split("/")
    var data = text.as_bytes()
    var path = PathSegments(data)
    var absolute = len(data) > 0 and data[0] == 47
    assert_equal(path.is_absolute(), absolute)
    var size = len(fields) - Int(absolute) if len(data) > Int(absolute) else 0
    assert_equal(len(path), size)
    var i = 0
    var offset = Int(absolute)
    for segment in path:
        var bytes = fields[i + Int(absolute)].as_bytes()
        assert_equal(segment.start, offset)
        assert_equal(segment.end, offset + len(bytes))
        assert_equal(segment.encoded == bytes, True)
        if len(bytes):
            assert_equal(
                segment.encoded.unsafe_ptr() == data[offset:].unsafe_ptr(), True
            )
        offset = segment.end + 1
        i += 1
    assert_equal(i, size)
    assert_equal(len(path), size)
    for j in range(size):
        var part = path.__next__()
        assert_equal(part.encoded == fields[j + Int(absolute)].as_bytes(), True)
        assert_equal(len(path), size - 1 - j)
        assert_equal(path.is_absolute(), absolute)
    with assert_raises():
        _ = path.__next__()


def _first[
    origin: ImmOrigin
](input: ImmSpan[UInt8, origin]) raises -> PathSegment[origin]:
    var parts = PathSegments(input)
    return parts.__next__()


def test_path_segments_raw_slices_and_lifetime() raises:
    for s in [
        "",
        "/",
        "//",
        "///",
        "a",
        "a/b/",
        "/x///y",
        "/.",
        "./",
        "/./",
        "./abc/../d",
        "/:@!$&'()*+,;=",
        "a:b/%2F%2f/+/%00/%ff",
    ]:
        _check_path(s)
    var source = String("XY/%2f//last!ZZ")
    var data = source.as_bytes()[2 : source.byte_length() - 2]
    var part = _first(data)
    assert_equal(part.start, 1)
    assert_equal(part.end, 4)
    assert_equal(part.encoded == StringSpan("%2f").as_bytes(), True)
    var decoded = percent_decode(part.encoded)
    assert_equal(Span(decoded) == StringSpan("/").as_bytes(), True)
    var path = PathSegments(data)
    var retained = path.__next__()
    var copy = path.copy()
    assert_equal(len(copy), 2)
    assert_equal(len(path.__next__().encoded), 0)
    assert_equal(
        path.__next__().encoded == StringSpan("last!").as_bytes(), True
    )
    assert_equal(len(path), 0)
    assert_equal(len(copy), 2)
    assert_equal(retained.encoded == part.encoded, True)


def test_path_segments_exhaustive_and_invalid_bytes() raises:
    var alphabet = StringSpan("a/.+").as_bytes()
    for n in range(8):
        for code in range(1 << (2 * n)):
            var raw = List[UInt8]()
            for i in range(n):
                raw.append(alphabet[(code >> (2 * i)) & 3])
            var s = String(from_utf8=Span(raw))
            _check_path(s)
    for c in [
        0,
        32,
        34,
        35,
        60,
        62,
        63,
        91,
        92,
        93,
        94,
        96,
        123,
        124,
        125,
        127,
        128,
        255,
    ]:
        var bytes: List[UInt8] = [47, 97, 47, UInt8(c)]
        with assert_raises(error=URLError.invalid_character(3)):
            _ = PathSegments(Span(bytes))
    with assert_raises(error=URLError.incomplete_escape(3)):
        _ = PathSegments(StringSpan("ab/%f").as_bytes())
    with assert_raises(error=URLError.invalid_escape(4)):
        _ = PathSegments(StringSpan("ab/%/a").as_bytes())
    var many = String("/") * 65536
    var path = PathSegments(many.as_bytes())
    assert_equal(len(path), 65536)
    var seen = 0
    for part in path:
        seen += 1
        assert_equal(part.start, seen)
        assert_equal(part.end, seen)
    assert_equal(seen, 65536)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
