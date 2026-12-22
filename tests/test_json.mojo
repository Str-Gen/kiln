"""JSON grammar, chunk boundaries and exact byte offsets."""

from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    JSONError,
    JSONToken,
    JSONTokenKind,
    JSONValidator,
    json_tokens,
    validate_json,
)


def _split(
    input: ImmSpan[UInt8, _], cut: Int, limit: Int = 128
) raises JSONError -> List[JSONToken]:
    var parser = JSONValidator(max_depth=limit)
    var events = List[JSONToken]()

    def collect(token: JSONToken) {mut events}:
        events.append(token)

    parser.feed(input[:cut], collect)
    parser.feed(input[cut:cut], collect)
    parser.feed(input[cut:], collect)
    parser.finish(collect)
    return events^


def _valid(text: StringSpan) raises:
    var input = text.as_bytes()
    validate_json(input)
    var expected = json_tokens(input)
    for cut in range(len(input) + 1):
        assert_equal(_split(input, cut), expected)


def _invalid_bytes(input: ImmSpan[UInt8, _], expected: JSONError) raises:
    with assert_raises(error=expected):
        validate_json(input)
    for cut in range(len(input) + 1):
        with assert_raises(error=expected):
            _ = _split(input, cut)


def _invalid(text: StringSpan, expected: JSONError) raises:
    _invalid_bytes(text.as_bytes(), expected)


def test_json_offsets_and_every_token_kind() raises:
    var parts: List[String] = [
        "{",
        '"key"',
        ":",
        "[",
        "null",
        ",",
        "true",
        ",",
        "false",
        ",",
        "-1.0E+4",
        ",",
        '"é😀"',
        ",",
        "{}",
        "]",
        ",",
        '"x\\u0000"',
        ":",
        "[]",
        "}",
    ]
    comptime K = JSONTokenKind
    var kinds: List[K] = [
        K.object_start,
        K.key,
        K.colon,
        K.array_start,
        K.null_value,
        K.comma,
        K.true_value,
        K.comma,
        K.false_value,
        K.comma,
        K.number,
        K.comma,
        K.string,
        K.comma,
        K.object_start,
        K.array_end,
        K.comma,
        K.key,
        K.colon,
        K.array_start,
        K.object_end,
    ]
    var text = String(" \t")
    var expected = List[JSONToken]()
    for i in range(len(parts)):
        var at = text.byte_length()
        text.write(parts[i])
        if parts[i] == "{}" or parts[i] == "[]":
            expected.append(JSONToken(kinds[i], at, at + 1))
            var end = K.object_end if parts[i] == "{}" else K.array_end
            expected.append(JSONToken(end, at + 1, at + 2))
        else:
            expected.append(JSONToken(kinds[i], at, text.byte_length()))
        text.write("\r\n")
    assert_equal(json_tokens(text.as_bytes()), expected)
    _valid(text)
    for good in [
        "0",
        "-0",
        "0e0",
        "-3.1E+09",
        "9e-99999999999999999999",
        "true",
        "false",
        "null",
        '[[],{},"",1,2.0]',
        '{"a":1,"a":2}',
        '"\\"\\\\\\/\\b\\f\\n\\r\\t"',
        '"\\u0000\\uD7FF\\uE000\\ud800\\udc00\\uDBFF\\uDFFF"',
        '"aé☃😀z"',
        " \t [true,false,null] \r\n",
    ]:
        _valid(good)


def test_json_error_offsets_all_cuts() raises:
    _invalid("", JSONError.unexpected_end(0))
    _invalid(" ", JSONError.unexpected_end(1))
    _invalid("tru", JSONError.unexpected_end(3))
    _invalid("trUe", JSONError.syntax(2))
    _invalid("nil", JSONError.syntax(1))
    _invalid("null true", JSONError.extra_data(5))
    _invalid("1,", JSONError.extra_data(1))
    _invalid("[]{}", JSONError.extra_data(2))
    _invalid("[", JSONError.unexpected_end(1))
    _invalid("[,1]", JSONError.syntax(1))
    _invalid("[1,]", JSONError.syntax(3))
    _invalid("[1 2]", JSONError.syntax(3))
    _invalid("{]", JSONError.syntax(1))
    _invalid("{a:0}", JSONError.syntax(1))
    _invalid('{"a" 1}', JSONError.syntax(5))
    _invalid('{"a":}', JSONError.syntax(5))
    _invalid('{"a":1,}', JSONError.syntax(7))
    _invalid("/*x*/0", JSONError.syntax(0))
    _invalid("+1", JSONError.syntax(0))
    _invalid("01", JSONError.invalid_number(1))
    _invalid("-00", JSONError.invalid_number(2))
    _invalid("-]", JSONError.invalid_number(1))
    _invalid("1.]", JSONError.invalid_number(2))
    _invalid("1e-]", JSONError.invalid_number(3))
    _invalid("1e", JSONError.unexpected_end(2))
    _invalid("1.", JSONError.unexpected_end(2))
    _invalid("-.1", JSONError.invalid_number(1))
    _invalid('"a', JSONError.unexpected_end(2))
    _invalid('"\\', JSONError.unexpected_end(2))
    _invalid('"a\t"', JSONError.syntax(2))
    _invalid('"a\\v"', JSONError.invalid_escape(3))
    _invalid('"\\u0g00"', JSONError.invalid_escape(4))
    _invalid('"\\uDC00"', JSONError.invalid_escape(6))
    _invalid('"\\uD800x"', JSONError.invalid_escape(7))
    _invalid('"\\uD800\\n"', JSONError.invalid_escape(8))
    _invalid('"\\uD800\\u0000"', JSONError.invalid_escape(12))
    _invalid('"\\uD800\\uDE', JSONError.unexpected_end(11))


def _valid_utf8(bytes: ImmSpan[UInt8, _]) -> Bool:
    try:
        _ = String(from_utf8=bytes)
        return True
    except:
        return False


def test_json_utf8_overlap() raises:
    for first in range(128, 256):
        for second in [0x80, 0x8F, 0x90, 0x9F, 0xA0, 0xBF, 0xC0]:
            for n in range(1, 5):
                var data: List[UInt8] = [
                    34,
                    UInt8(first),
                    UInt8(second),
                    128,
                    128,
                    34,
                ]
                data[n + 1] = 34
                var ok = True
                try:
                    validate_json(Span(data)[: n + 2])
                except:
                    ok = False
                assert_equal(ok, _valid_utf8(Span(data)[1 : n + 1]))
    _invalid_bytes([34, 192, 128, 34], JSONError.invalid_utf8(1))
    _invalid_bytes([34, 224, 159, 128, 34], JSONError.invalid_utf8(2))
    _invalid_bytes([34, 237, 160, 128, 34], JSONError.invalid_utf8(2))
    _invalid_bytes([34, 244, 144, 128, 128, 34], JSONError.invalid_utf8(2))
    _invalid_bytes([34, 226, 130, 34], JSONError.invalid_utf8(3))
    _invalid_bytes([34, 226, 130], JSONError.unexpected_end(3))


def _small_value(data: ImmSpan[UInt8, _], var at: Int) -> Int:
    # Recursive, independent grammar for zero and arrays.
    if at < 0 or at >= len(data):
        return -1
    if data[at] == 48:
        return at + 1
    if data[at] != 91:
        return -1
    at += 1
    if at < len(data) and data[at] == 93:
        return at + 1
    while True:
        at = _small_value(data, at)
        if at < 0 or at >= len(data):
            return -1
        if data[at] == 93:
            return at + 1
        if data[at] != 44:
            return -1
        at += 1


def test_json_exhaustive_small_array_grammar() raises:
    var alphabet: List[UInt8] = [48, 91, 93, 44]
    for n in range(8):
        for code in range(1 << (2 * n)):
            var data = List[UInt8]()
            for i in range(n):
                data.append(alphabet[(code >> (2 * i)) & 3])
            var ok = True
            try:
                validate_json(data)
            except:
                ok = False
            assert_equal(ok, _small_value(data, 0) == n)


def test_json_depth_reset_and_terminal_errors() raises:
    with assert_raises(error=JSONError.invalid_depth()):
        _ = JSONValidator(max_depth=-1)
    validate_json(StringSpan("42").as_bytes(), max_depth=0)
    with assert_raises(error=JSONError.depth_limit(0)):
        validate_json(StringSpan("[]").as_bytes(), max_depth=0)
    var text = String("[") * 8192 + "true" + String("]") * 8192
    validate_json(text.as_bytes(), max_depth=8192)
    with assert_raises(error=JSONError.depth_limit(8191)):
        validate_json(text.as_bytes(), max_depth=8191)
    var parser = JSONValidator(max_depth=2)
    var small = String('[{"x":[]}]')
    with assert_raises(error=JSONError.depth_limit(6)):
        parser.feed(small.as_bytes())
    assert_equal(parser.consumed(), 6)
    with assert_raises(error=JSONError.closed()):
        parser.finish()
    parser.reset()
    assert_equal(parser.consumed(), 0)
    var input = String('[{"x":true}]')
    for i in range(input.byte_length()):
        parser.feed(input.as_bytes()[i : i + 1])
    parser.finish()
    assert_equal(parser.consumed(), input.byte_length())
    with assert_raises(error=JSONError.closed()):
        parser.feed(input.as_bytes()[:0])
    parser.reset()
    parser._offset = Int.max
    with assert_raises(error=JSONError.offset_overflow()):
        parser.feed(input.as_bytes())
    assert_equal(parser.consumed(), Int.max)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
