"""Test escaping against explicit pairs and every sequence of short fragments."""
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    INFOLexer,
    INFOError,
    read_property_info,
    escape_info,
    unescape_info,
)


def test_escape_alphabet() raises:
    var text = String("\0\x07\x08\x0c\n\r\t\x0b\"'\\\x01{};東京")
    var encoded = String("\\0\\a\\b\\f\\n\\r\t\\v\\\"'\\\\\x01{};東京")
    assert_equal(escape_info(text), encoded)
    assert_equal(unescape_info(encoded), text)
    assert_equal(unescape_info("\\t\\'"), "\t'")
    assert_equal(escape_info("", max_bytes=0), "")
    assert_equal(unescape_info(""), "")
    assert_equal(unescape_info('"\0; {}'), '"\0; {}')
    var bare = read_property_info("a\\nb c\\td")
    assert_equal(bare.key(bare.child(bare.root(), 0)), "a\nb")
    assert_equal(bare.value(bare.child(bare.root(), 0)), "c\td")


def _escapes[width: Int]() raises:
    var plain: List[String] = [
        "A",
        "\0",
        "\n",
        '"',
        "\\",
        "α",
        "🙂",
        "\t",
        "\x07",
    ]
    var escaped: List[String] = [
        "A",
        "\\0",
        "\\n",
        '\\"',
        "\\\\",
        "α",
        "🙂",
        "\t",
        "\\a",
    ]
    var pad = String("p") * 134
    for i in range(9 * 9 * 9):
        var raw = String(pad[byte = : i % 134])
        var expected = raw.copy()
        var j = i
        for _ in range(3):
            raw.write(plain[j % 9])
            expected.write(escaped[j % 9])
            j //= 9
        var offset = i % 65
        var source = String(pad[byte=:offset], raw)
        var encoded = escape_info[width](
            source[byte=offset:], max_bytes=expected.byte_length()
        )
        assert_equal(encoded, expected)
        var wrapped = String(pad[byte=:offset], '"', expected, '"')
        assert_equal(
            unescape_info[width](
                wrapped[byte = offset + 1 : wrapped.byte_length() - 1]
            ),
            raw,
        )
        var lexer = INFOLexer(wrapped[byte=offset:])
        var token = lexer.next[width]().value()
        assert_equal(token.decoded[width](), raw)
        var caught = False
        try:
            _ = escape_info[width](
                source[byte=offset:], max_bytes=expected.byte_length() - 1
            )
        except e:
            caught = True
            assert_equal(e, INFOError.output_limit())
        assert_true(caught)


def test_products_and_tails() raises:
    comptime for p in range(7):
        _escapes[1 << p]()


def test_bad_letter() raises:
    var suffixes: List[String] = ["q", "é", "🙂", " ", "9", "\x01", "\0", ""]
    for s in suffixes:
        var caught = False
        try:
            _ = unescape_info[32](String("東京\\n!\\", s))
        except e:
            caught = True
            assert_equal(e, INFOError.bad_escape(9))
        assert_true(caught)
    var cursor = INFOLexer(StringSpan('  "東京\\n!\\q"'))
    var token = cursor.next().value()
    var caught = False
    try:
        _ = token.decoded()
    except e:
        caught = True
        assert_equal(e, INFOError.bad_escape(12))
    assert_true(caught)
    caught = False
    try:
        _ = escape_info("", max_bytes=-1)
    except e:
        caught = True
        assert_equal(e, INFOError.invalid_limit())
    assert_true(caught)


def test_many_fragments() raises:
    var input = String("k ")
    var expected = String()
    for i in range(4097):
        var part = String("a", i)
        input.write('"', part, '\\n" \\ ;comment\r\n')
        expected.write(part, "\n")
    input.write('"Ω" z done')
    expected.write("Ω")
    var tree = read_property_info[32](input)
    assert_equal(tree.value(tree.child(tree.root(), 0)), expected)
    assert_equal(tree.value(tree.child(tree.root(), 1)), "done")


def _dense[width: Int]() raises:
    for pad in range(65):
        for slashes in range(9):
            var prefix = String("x") * pad
            var body = String(prefix, String("\\") * slashes, '"\n;🙂')
            var wire = String(prefix, String("\\\\") * slashes, '\\"\\n;🙂')
            var document = String('k "', wire, wire, wire, '" z 1')
            var tree = read_property_info[width](document)
            assert_equal(
                tree.value(tree.child(tree.root(), 0)), String(body, body, body)
            )
            assert_equal(tree.value(tree.child(tree.root(), 1)), "1")
            assert_equal(escape_info[width](body), wire)
            var cursor = INFOLexer(StringSpan(document))
            _ = cursor.next[width]()
            var quoted = cursor.next[width]().value()
            assert_equal(quoted.end, 4 + 3 * wire.byte_length())
            assert_equal(cursor.next[width]().value().raw, "z")


def test_adjacent_delimiters() raises:
    comptime for p in range(7):
        _dense[1 << p]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
