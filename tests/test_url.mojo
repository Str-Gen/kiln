"""Independent byte models for URI encodings, components and delimiters."""

from std.collections import Array, ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import URLError, percent_decode, percent_encode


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


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
