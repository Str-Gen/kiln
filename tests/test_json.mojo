"""JSON grammar, chunk boundaries and exact byte offsets."""

from std.collections import ImmSpan
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    JSONDocument,
    JSONKind,
    JSONAccessError,
    JSONDuplicates,
    JSONNumbers,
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


def test_json_tree_escapes_and_ownership() raises:
    var raw = String(
        '{"a\\u0062":["é\\uD83D\\uDE00\\u0000","\\b\\f\\n\\r\\t\\/\\\\\\""],"n":-0.00e+2,"":false}'
    )
    var doc = JSONDocument(raw.as_bytes())
    raw = String("discarded")
    var copy = doc.copy()
    var moved = doc^
    assert_equal(len(moved), 6)
    assert_equal(moved.kind(0), JSONKind.object)
    var array = moved.member(0, "ab")
    assert_equal(moved.kind(array), JSONKind.array)
    assert_equal(moved.key(0, 0), "ab")
    assert_equal(moved.key(0, 2), "")
    assert_equal(moved.child_count(0), 3)
    assert_equal(moved.child_count(array), 2)
    assert_equal(moved.text(moved.child(array, 0)), "é😀\0")
    assert_equal(moved.text(moved.child(array, 1)), '\b\f\n\r\t/\\"')
    var number = copy.member(0, "n")
    assert_equal(copy.text(number), "-0.00e+2")
    assert_equal(bitcast[.uint64](copy.number(number)), UInt64(1) << 63)
    assert_equal(copy.kind(copy.member(0, "")), JSONKind.false_value)
    assert_equal(copy.child_count(number), 0)
    var changed = copy.text(number)
    changed.write("!")
    assert_equal(copy.text(number), "-0.00e+2")


def test_json_tree_decoded_duplicates_and_numeric_policies() raises:
    var text = String('{"x":0,"\\u0078":1,"x":2}')
    with assert_raises(error=JSONError.duplicate_key(7)):
        _ = JSONDocument(text.as_bytes())
    var doc = JSONDocument(text.as_bytes(), duplicates=JSONDuplicates.preserve)
    assert_equal(doc.child_count(0), 3)
    for i in range(3):
        assert_equal(doc.key(0, i), "x")
        assert_equal(doc.number(doc.child(0, i)), Float64(i))
    with assert_raises(error=JSONAccessError.ambiguous_key):
        _ = doc.member(0, "x")
    var scoped = JSONDocument(
        StringSpan('{"a":{"a":1},"b":{"a":2}}').as_bytes()
    )
    assert_equal(scoped.number(scoped.member(scoped.member(0, "b"), "a")), 2)
    for raw in ["1e309", "-1e-500", "4e9999999999999999999999999"]:
        var bytes = String("[0,") + String(raw) + "]"
        var exact = JSONDocument(bytes.as_bytes())
        assert_equal(exact.text(exact.child(0, 1)), String(raw))
        with assert_raises(error=JSONAccessError.out_of_range):
            _ = exact.number(exact.child(0, 1))
        with assert_raises(error=JSONError.number_range(3)):
            _ = JSONDocument(bytes.as_bytes(), numbers=JSONNumbers.finite)
    var number = JSONDocument(
        StringSpan("9007199254740993").as_bytes(), numbers=JSONNumbers.finite
    )
    assert_equal(number.text(0), "9007199254740993")
    assert_equal(number.number(0), Float64(9007199254740992))


def test_json_tree_access_and_failed_construction() raises:
    var input = String('{"key":[0,true,null]}')
    var doc = JSONDocument(input.as_bytes())
    for i in [-1, len(doc), Int.max]:
        with assert_raises(error=JSONAccessError.invalid_node):
            _ = doc.kind(i)
        with assert_raises(error=JSONAccessError.invalid_node):
            _ = doc.child_count(i)
        with assert_raises(error=JSONAccessError.invalid_node):
            _ = doc.member(i, "")
    with assert_raises(error=JSONAccessError.missing_key):
        _ = doc.member(0, "no")
    with assert_raises(error=JSONAccessError.not_object):
        _ = doc.key(1, 0)
    with assert_raises(error=JSONAccessError.not_object):
        _ = doc.member(2, "key")
    with assert_raises(error=JSONAccessError.not_container):
        _ = doc.child(2, 0)
    with assert_raises(error=JSONAccessError.invalid_index):
        _ = doc.key(0, 1)
    with assert_raises(error=JSONAccessError.invalid_index):
        _ = doc.child(1, -1)
    with assert_raises(error=JSONAccessError.not_text):
        _ = doc.text(0)
    with assert_raises(error=JSONAccessError.not_number):
        _ = doc.number(3)
    var deep = String("[") * 4096 + "null" + String("]") * 4096
    var tree = JSONDocument(deep.as_bytes(), max_depth=4096)
    assert_equal(len(tree), 4097)
    assert_equal(tree.kind(4096), JSONKind.null_value)
    var long = String("a") * 512
    var bad = String('{"x":"') + long + '","y":' + deep + ',"x":null}'
    for _ in range(32):
        with assert_raises(
            error=JSONError.duplicate_key(bad.byte_length() - 9)
        ):
            _ = JSONDocument(bad.as_bytes(), max_depth=4097)
    assert_equal(doc.child_count(0), 1)


@fieldwise_init
struct _Entry(Copyable, Movable):
    var parent: Int
    var key: String
    var kind: JSONKind
    var value: String


def _generate(
    mut state: UInt64,
    mut events: List[_Entry],
    depth: Int,
    parent: Int,
    key: String,
) -> String:
    state = state * 6364136223846793005 + 1442695040888963407
    var select = Int(state >> 56) % (5 if depth == 0 else 8)
    var kind = JSONKind.null_value
    var bytes = String("null")
    var value = String()
    if select == 1 or select == 2:
        kind = JSONKind.true_value if select == 1 else JSONKind.false_value
        bytes = String("true") if select == 1 else String("false")
    elif select == 3:
        kind = JSONKind.number
        value = String(Int(state >> 16) % 1000000 - 500000) + ".25"
        bytes = value.copy()
    elif select == 4:
        kind = JSONKind.string
        value = String("xé") + String(Int(state >> 32))
        bytes = String('"') + value + '"'
    elif select >= 5:
        kind = JSONKind.array if select == 5 else JSONKind.object
        bytes = String("[") if select == 5 else String("{")
    var index = len(events)
    events.append(_Entry(parent, key.copy(), kind, value^))
    if select >= 5:
        var count = Int(state >> 40) % 5
        for i in range(count):
            if i:
                bytes.write(",")
            var name = String()
            if select != 5:
                name = String("k") + String(i)
                bytes.write('"', name, '":')
            bytes.write(_generate(state, events, depth - 1, index, name))
        if select == 5:
            bytes.write("]")
        else:
            bytes.write("}")
    return bytes^


def test_json_tree_generated_event_model() raises:
    var state = UInt64(20261222)
    for _ in range(2048):
        var events = List[_Entry]()
        var text = _generate(state, events, 6, -1, "")
        var doc = JSONDocument(text.as_bytes())
        assert_equal(len(doc), len(events))
        var counts = List[Int](length=len(events), fill=0)
        for i in range(len(events)):
            ref event = events[i]
            assert_equal(doc.kind(i), event.kind)
            if event.kind == JSONKind.string or event.kind == JSONKind.number:
                assert_equal(doc.text(i), event.value)
            if event.kind == JSONKind.number:
                assert_equal(doc.number(i), atof(event.value))
            var p = event.parent
            if p >= 0:
                var pos = counts[p]
                assert_equal(doc.child(p, pos), i)
                if event.key:
                    assert_equal(doc.key(p, pos), event.key)
                    assert_equal(doc.member(p, event.key), i)
                counts[p] += 1
        for i in range(len(events)):
            assert_equal(doc.child_count(i), counts[i])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
