from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    decode_escaped_list,
    EscapedListError,
    decode_escaped_fields,
    EscapedFields,
)


def _check(text: StringSpan, expected: List[String]) raises:
    comptime for width in [1, 8, 16, 32, 64]:
        var got = decode_escaped_list[width](text.as_bytes())
        assert_equal(len(got), len(expected))
        for i in range(len(got)):
            assert_equal(String(from_utf8=Span(got[i])), expected[i])


def test_escaped_fields() raises:
    _check("", List[String]())
    _check(",", [String(""), String("")])
    _check(",,x,", [String(""), String(""), String("x"), String("")])
    _check('""', [String("")])
    _check('"a,b",x\\,y,z', [String("a,b"), String("x,y"), String("z")])
    _check(
        'x""y,\\n,\\",\\\\',
        [String("xy"), String("\n"), String('"'), String("\\")],
    )
    _check('東京,"é\\,β",🔥', [String("東京"), String("é,β"), String("🔥")])
    # Boost toggles a quote flag even inside a field and accepts a final open quote.
    _check('a"b,c', [String("ab,c")])


def test_configured_bytes_and_ownership() raises:
    var data: List[UInt8] = [255, 1, 7, 12, 7, 1, 0, 1, 12, 254, 1]
    var fields = decode_escaped_list[8](data, delimiter=1, quote=7, escape=0)
    data.clear()
    var left: List[UInt8] = [255]
    var mid: List[UInt8] = [12]
    var more: List[UInt8] = [1, 12, 254]
    assert_equal(len(fields), 4)
    assert_equal(fields[0], left)
    assert_equal(fields[1], mid)
    assert_equal(fields[2], more)
    assert_equal(len(fields[3]), 0)
    fields[0][0] = 42
    assert_equal(fields[1][0], 12)


def test_stdlib_on_plain_nonempty_rows() raises:
    for text in ["x", ",", "x,,", ",x,z,", "é,π,α", "a\0b,c\0d"]:
        var row = StringSpan(text)
        var parts = row.split(",")
        comptime for width in [1, 8, 16, 32, 64]:
            var separate = decode_escaped_list[width](row.as_bytes())
            var packed = decode_escaped_fields[width](row.as_bytes())
            assert_equal(len(separate), len(parts))
            assert_equal(len(packed), len(parts))
            for i in range(len(parts)):
                assert_equal(
                    String(from_utf8=Span(separate[i])), String(parts[i])
                )
                assert_equal(String(from_utf8=packed[i]), String(parts[i]))


def test_newline_code_precedes_custom_marker() raises:
    # Escaped lowercase n always means LF, including when n is a marker.
    var data: List[UInt8] = [92, 110, 110, 92, 110]
    var expected: List[UInt8] = [10]
    var fields = decode_escaped_list[8](data, delimiter=110)
    assert_equal(len(fields), 2)
    assert_equal(fields[0], expected)
    assert_equal(fields[1], expected)


def test_dialect_and_errors() raises:
    var blank = List[UInt8]()
    with assert_raises(error=EscapedListError.invalid_dialect()):
        _ = decode_escaped_list(blank, escape=44)
    with assert_raises(error=EscapedListError.invalid_dialect()):
        _ = decode_escaped_list(blank, delimiter=34)
    with assert_raises(error=EscapedListError.invalid_dialect()):
        _ = decode_escaped_list(blank, quote=92)
    for n in range(131):
        var data = List[UInt8](length=n + 1, fill=97)
        data[n] = 92
        comptime for width in [1, 8, 16, 32, 64]:
            with assert_raises(error=EscapedListError.dangling_escape(n)):
                _ = decode_escaped_list[width](data)
        data.append(120)
        data.append(92)
        comptime for width in [1, 8, 16, 32, 64]:
            with assert_raises(error=EscapedListError.unknown_escape(n)):
                _ = decode_escaped_list[width](data)
    with assert_raises(error=EscapedListError.unclosed_quote(4)):
        _ = decode_escaped_list[16, True](StringSpan('a,b,"c').as_bytes())


def test_offset_round_trip_all_bytes() raises:
    for offset in range(17):
        var source = List[UInt8](length=offset, fill=92)
        var expected = List[List[UInt8]]()
        for i in range(19):
            if i:
                source.append(44)
            var field = List[UInt8]()
            for j in range(256):
                var x = UInt8(17 * j + i)
                if x == 44 or x == 34 or x == 92 or x == 10:
                    source.append(92)
                source.append(110 if x == 10 else x)
                field.append(x)
            expected.append(field^)
        comptime for width in [1, 8, 16, 32, 64]:
            var got = decode_escaped_list[width](Span(source)[offset:])
            assert_equal(got, expected)


def test_cross_block_escaped_quotes() raises:
    for n in range(130):
        var buf = List[UInt8](length=n, fill=97)
        buf.extend(StringSpan('\\"\\,\\\\\\n,').as_bytes())
        var expected = List[UInt8](length=n, fill=97)
        expected.extend(StringSpan('",\\\n').as_bytes())
        comptime for width in [1, 8, 16, 32, 64]:
            var fields = decode_escaped_list[width, True](buf)
            assert_equal(len(fields), 2)
            assert_equal(fields[0], expected)
            assert_equal(len(fields[1]), 0)


def test_packed_field_ownership_and_bounds() raises:
    var data = List[UInt8]()
    data.extend(StringSpan(',a\\,b,"é,α",,\\\\,').as_bytes())
    var fields = decode_escaped_fields[16](data)
    var copy = fields.copy()
    data.clear()
    assert_equal(len(fields), 6)
    assert_equal(len(fields[0]), 0)
    assert_equal(String(from_utf8=fields[1]), "a,b")
    assert_equal(String(from_utf8=fields[2]), "é,α")
    assert_equal(len(fields[3]), 0)
    assert_equal(String(from_utf8=copy[4]), "\\")
    assert_equal(len(copy[5]), 0)
    with assert_raises(error=EscapedListError.out_of_bounds(-1)):
        _ = fields[-1]
    with assert_raises(error=EscapedListError.out_of_bounds(6)):
        _ = copy[6]
    with assert_raises(error=EscapedListError.out_of_bounds(0)):
        _ = EscapedFields()[0]
    assert_equal(len(decode_escaped_fields(data)), 0)


def test_packed_offsets_match_independent_lists() raises:
    for size in range(129):
        var buf = List[UInt8](length=size + 1, fill=255)
        for _ in range(33):
            buf.extend(StringSpan(',"q,r",s\\,t,\\n,').as_bytes())
        var data = Span(buf)[1:]
        var expected = decode_escaped_list(data)
        comptime for width in [1, 8, 16, 32, 64]:
            var fields = decode_escaped_fields[width](data)
            assert_equal(len(fields), len(expected))
            for i in range(len(fields)):
                var field = fields[i]
                assert_equal(len(field), len(expected[i]))
                for j in range(len(field)):
                    assert_equal(field[j], expected[i][j])
    with assert_raises(error=EscapedListError.dangling_escape(3)):
        _ = decode_escaped_fields[32](StringSpan("a,b\\").as_bytes())
    with assert_raises(error=EscapedListError.unclosed_quote(1)):
        _ = decode_escaped_fields[32, True](StringSpan(',"b').as_bytes())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
