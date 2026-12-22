"""JSON grammar, chunk boundaries and exact byte offsets."""

from std.collections import ImmSpan
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    json_pointer,
    JSONPointerError,
    JSONSerializer,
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
    assert_equal(raw, "discarded")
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


def _serialize(doc: JSONDocument, width: Int) raises -> String:
    var stream = JSONSerializer(doc)
    var output = List[UInt8]()
    var buf = List[UInt8](length=width + 2, fill=239)
    while not stream.done():
        assert_equal(stream.write(Span(buf)[1:1]), 0)
        assert_equal(stream.done(), False)
        for i in range(width):
            buf[i + 1] = 239
        var n = stream.write(Span(buf)[1 : width + 1])
        assert_equal(n > 0 and n <= width, True)
        assert_equal(n == width or stream.done(), True)
        assert_equal(buf[0], 239)
        for j in range(n + 1, width + 2):
            assert_equal(buf[j], 239)
        output.extend(Span(buf)[1 : n + 1])
    var saved = buf.copy()
    assert_equal(stream.write(buf), 0)
    assert_equal(buf, saved)
    return String(from_utf8=Span(output))


def _capacities(source: String, expected: String) raises:
    var doc = JSONDocument(
        source.as_bytes(), duplicates=JSONDuplicates.preserve
    )
    var bytes = expected.as_bytes()
    for cap in range(len(bytes) + 3):
        var buf = List[UInt8](length=cap + 2, fill=211)
        var stream = JSONSerializer(doc)
        assert_equal(stream.done(), False)
        var n = stream.write(Span(buf)[1 : cap + 1])
        assert_equal(n, min(cap, len(bytes)))
        assert_equal(stream.done(), n == len(bytes))
        assert_equal(Span(buf)[1 : n + 1] == bytes[:n], True)
        assert_equal(buf[0], 211)
        for i in range(n + 1, cap + 2):
            assert_equal(buf[i], 211)
        var moved = stream^
        var rest = List[UInt8](length=len(bytes) - n, fill=0)
        assert_equal(moved.write(rest), len(rest))
        assert_equal(Span(rest) == bytes[n:], True)
        assert_equal(moved.done(), True)
        moved.reset()
        assert_equal(moved.done(), False)
        assert_equal(moved.write(buf), min(len(buf), len(bytes)))
        moved.reset()
        var all_bytes = List[UInt8](length=len(bytes), fill=0)
        assert_equal(moved.write(all_bytes), len(bytes))
        assert_equal(Span(all_bytes) == bytes, True)
        assert_equal(moved.done(), True)
        if cap:
            assert_equal(_serialize(doc, cap), expected)


def test_json_serializer_every_capacity_and_escape() raises:
    _capacities(
        '  { "n" : -0.00E+001 , "x":[null, true,false, 1e9999], "x" : {} } \t',
        '{"n":-0.00E+001,"x":[null,true,false,1e9999],"x":{}}',
    )
    _capacities(
        '"\\u0000\\u001b\\uD83D\\uDE00é\\t\\n\\r\\b\\f\\u002F\\u005C\\u0022"',
        '"\\u0000\\u001b😀é\\t\\n\\r\\b\\f/\\\\\\""',
    )
    _capacities(
        '{"\\u0022\\u000a\\u007E":[], "":"", "a": [ [{},[]],0 ]}',
        '{"\\"\\n~":[],"":"","a":[[{},[]],0]}',
    )
    for primitive in ["null", "true", "false", "0", "-1", "[]", "{}", '""']:
        _capacities(String(primitive), String(primitive))
    var source = String('"')
    var expected = String('"')
    for i in range(32):
        var digits = hex(i, prefix="")
        if i < 16:
            var padded = String("0") + digits
            digits = padded^
        source.write("\\u00", digits)
        if i == 8:
            expected.write("\\b")
        elif i == 9:
            expected.write("\\t")
        elif i == 10:
            expected.write("\\n")
        elif i == 12:
            expected.write("\\f")
        elif i == 13:
            expected.write("\\r")
        else:
            expected.write("\\u00", digits)
    source.write('"')
    expected.write('"')
    _capacities(source, expected)


def test_json_serializer_generated_round_trips_and_stack() raises:
    var state = UInt64(20261222)
    for i in range(1024):
        var events = List[_Entry]()
        var text = _generate(state, events, 6, -1, "")
        var doc = JSONDocument(text.as_bytes())
        var result = _serialize(doc, (i % 31) + 1)
        assert_equal(result, text)
        var again = JSONDocument(result.as_bytes())
        assert_equal(len(again), len(events))
        for j in range(len(events)):
            ref event = events[j]
            assert_equal(again.kind(j), event.kind)
            if event.kind == JSONKind.string or event.kind == JSONKind.number:
                assert_equal(again.text(j), event.value)
    var nested = String("[") * 8192 + '{"\\t":"é"}' + String("]") * 8192
    var deep = JSONDocument(nested.as_bytes(), 8193)
    assert_equal(_serialize(deep, 1), nested)


def test_json_pointer_keys_escapes_and_errors() raises:
    var text = String(
        '{"":[{"a/b":{"x~y":"ok"}}],"~1":42,"/":false,"é":{"\\u0000":true},"a":[null,false],"0":[],"-":1,"a%b":2}'
    )
    var doc = JSONDocument(text.as_bytes())
    assert_equal(json_pointer(doc, ""), 0)
    assert_equal(json_pointer(doc, "/"), doc.member(0, ""))
    assert_equal(doc.text(json_pointer(doc, "//0/a~1b/x~0y")), "ok")
    assert_equal(doc.text(json_pointer(doc, "/~01")), "42")
    assert_equal(doc.kind(json_pointer(doc, "/~1")), JSONKind.false_value)
    assert_equal(doc.kind(json_pointer(doc, "/é/\0")), JSONKind.true_value)
    assert_equal(doc.kind(json_pointer(doc, "/0")), JSONKind.array)
    assert_equal(doc.text(json_pointer(doc, "/-")), "1")
    assert_equal(doc.text(json_pointer(doc, "/a%b")), "2")
    with assert_raises(error=JSONPointerError.missing_slash()):
        _ = json_pointer(doc, "#/")
    with assert_raises(error=JSONPointerError.invalid_escape(4)):
        _ = json_pointer(doc, "/é/~")
    with assert_raises(error=JSONPointerError.invalid_escape(7)):
        _ = json_pointer(doc, "/absent~2")
    with assert_raises(error=JSONPointerError.invalid_escape(9)):
        _ = json_pointer(doc, "/missing/~!")
    with assert_raises(error=JSONPointerError.missing_key(4)):
        _ = json_pointer(doc, "/é/missing")
    with assert_raises(error=JSONPointerError.scalar(5)):
        _ = json_pointer(doc, "/a/0/")
    with assert_raises(error=JSONPointerError.invalid_index(3)):
        _ = json_pointer(doc, "/a/")
    with assert_raises(error=JSONPointerError.invalid_index(4)):
        _ = json_pointer(doc, "/a/00")
    with assert_raises(error=JSONPointerError.invalid_index(4)):
        _ = json_pointer(doc, "/a/1b")
    with assert_raises(error=JSONPointerError.invalid_index(3)):
        _ = json_pointer(doc, "/a/~1")
    with assert_raises(error=JSONPointerError.past_end(3)):
        _ = json_pointer(doc, "/a/-")
    with assert_raises(error=JSONPointerError.index_out_of_range(3)):
        _ = json_pointer(doc, "/a/2")
    with assert_raises(error=JSONPointerError.index_out_of_range(3)):
        _ = json_pointer(doc, "/0/0")
    var limit = String("/a/") + String(Int.max)
    with assert_raises(error=JSONPointerError.index_out_of_range(3)):
        _ = json_pointer(doc, limit)
    with assert_raises(
        error=JSONPointerError.index_overflow(limit.byte_length())
    ):
        _ = json_pointer(doc, limit + "0")
    var dup = JSONDocument(
        StringSpan('{"k":{"x":1,"\\u0078":2}}').as_bytes(),
        duplicates=JSONDuplicates.preserve,
    )
    with assert_raises(error=JSONPointerError.ambiguous_key(3)):
        _ = json_pointer(dup, "/k/x")
    assert_equal(doc.kind(json_pointer(doc, "/a/1")), JSONKind.false_value)


def test_json_pointer_generated_paths_and_indices() raises:
    var state = UInt64(20261222)
    for _ in range(2048):
        var events = List[_Entry]()
        var text = _generate(state, events, 6, -1, "")
        var doc = JSONDocument(text.as_bytes())
        var paths = List[String]()
        var counts = List[Int](length=len(events), fill=0)
        for i in range(len(events)):
            ref event = events[i]
            var p = event.parent
            var path = String()
            if p >= 0:
                path.write(paths[p], "/")
                if event.key:
                    path.write(event.key)
                else:
                    path.write(counts[p])
                counts[p] += 1
            assert_equal(json_pointer(doc, path), i)
            paths.append(path^)
    var source = String("[")
    for i in range(1025):
        if i:
            source.write(",")
        source.write(i)
    source.write("]")
    var numbers = JSONDocument(source.as_bytes())
    for i in range(1025):
        var spelling = String(i)
        var path = String("/") + spelling
        assert_equal(json_pointer(numbers, path), atol(spelling) + 1)
        with assert_raises(error=JSONPointerError.invalid_index(2)):
            _ = json_pointer(numbers, String("/0") + spelling)
    var deep = String("[") * 8192 + "true" + String("]") * 8192
    var chain = JSONDocument(deep.as_bytes(), 8192)
    assert_equal(json_pointer(chain, String("/0") * 8192), 8192)


def test_json_pointer_generated_escaped_names() raises:
    var alphabet = StringSpan("a/~01").as_bytes()
    for n in range(6):
        var count = 1
        for _ in range(n):
            count *= 5
        for code in range(count):
            var name = String()
            var value = code
            for _ in range(n):
                name.write(chr(Int(alphabet[value % 5])))
                value //= 5
            var text = String('{"') + name + '":"result"}'
            var doc = JSONDocument(text.as_bytes())
            var path = String("/") + name.replace("~", "~0").replace("/", "~1")
            assert_equal(json_pointer(doc, path), 1)
            assert_equal(doc.text(json_pointer(doc, path)), "result")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
