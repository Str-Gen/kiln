"""Byte offsets, repeated errors, escaped boundaries and Unicode XML names."""
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_false,
    assert_true,
)
from datastructures import XMLLexer, XMLTokenKind, XMLError


comptime K = XMLTokenKind


def _fixture[width: Int]() raises:
    var s = String(
        "\ufeff<?xml version='1.0'?><α:名 a = 'A&amp;'"
        ' b="έ">Z&#9;<![CDATA[&amp;<>]]><!--ok--><n/></α:名  >'
    )
    var kinds: List[K] = [
        K.declaration,
        K.opening,
        K.attribute,
        K.attribute,
        K.end_open,
        K.text,
        K.cdata,
        K.comment,
        K.opening,
        K.empty_end,
        K.closing,
    ]
    var starts: List[Int] = [3, 24, 32, 45, 51, 52, 57, 76, 85, 87, 89]
    var ends: List[Int] = [24, 31, 44, 51, 52, 57, 76, 85, 87, 89, 100]
    var names: List[String] = [
        "",
        "α:名",
        "a",
        "b",
        "",
        "",
        "",
        "",
        "n",
        "",
        "α:名",
    ]
    var values: List[String] = [
        "<?xml version='1.0'?>",
        "",
        "A&",
        "έ",
        "",
        "Z\t",
        "&amp;<>",
        "ok",
        "",
        "",
        "",
    ]
    var lexer = XMLLexer(s)
    for i in range(len(kinds)):
        var other = lexer.copy()
        var token = lexer.next[width]().value()
        assert_equal(token.kind, kinds[i])
        assert_equal(token.start, starts[i])
        assert_equal(token.end, ends[i])
        assert_equal(token.name, names[i])
        assert_equal(token.decoded[width](), values[i])
        assert_equal(other.next[1]().value().start, token.start)
        assert_equal(
            token.raw,
            s[
                byte = token.raw_start : token.raw_start
                + token.raw.byte_length()
            ],
        )
        if token.raw:
            assert_true(
                token.raw.as_bytes().unsafe_ptr()
                == s.as_bytes()[token.raw_start :].unsafe_ptr()
            )
    assert_false(Bool(lexer.next()))
    assert_false(Bool(lexer.next()))


def test_fixtures() raises:
    comptime for i in range(7):
        _fixture[1 << i]()
    for empty in ["", "\ufeff"]:
        var lexer = XMLLexer(empty)
        assert_false(Bool(lexer.next()))


def _fail(s: StringSpan, consumed: Int, err: XMLError) raises:
    var lexer = XMLLexer(s)
    for _ in range(consumed):
        _ = lexer.next[16]().value()
    for _ in range(2):
        with assert_raises(error=err):
            _ = lexer.next[32]()


def test_malformed() raises:
    _fail("<", 0, XMLError.syntax(1))
    _fail("<1>", 0, XMLError.syntax(1))
    _fail("<π", 1, XMLError.unterminated(3))
    _fail("<x/y>", 1, XMLError.syntax(3))
    _fail("</  a>", 0, XMLError.syntax(2))
    _fail("</a b>", 0, XMLError.syntax(4))
    _fail("<x a>", 1, XMLError.syntax(4))
    _fail("<x a=1>", 1, XMLError.syntax(5))
    _fail("<x a='x'b='y'>", 2, XMLError.syntax(8))
    _fail("<x a='>", 1, XMLError.unterminated(7))
    _fail("<!----->", 0, XMLError.syntax(4))
    _fail("<!--a--b-->", 0, XMLError.syntax(5))
    _fail("<!--x", 0, XMLError.unterminated(5))
    _fail("<![CDATA[]]", 0, XMLError.unterminated(11))
    _fail("<!DOCTYPE x>", 0, XMLError.unsupported(0))
    _fail("<?pi?>", 0, XMLError.unsupported(0))
    _fail(" <?xml version='1.0'?>", 1, XMLError.unsupported(1))
    var s = String("<x a='é&bad;'>β&#0;")
    var lexer = XMLLexer(s)
    _ = lexer.next()
    var attr = lexer.next().value()
    with assert_raises(error=XMLError.reference(8)):
        _ = attr.decoded()
    _ = lexer.next()
    var data = lexer.next().value()
    with assert_raises(error=XMLError.reference(17)):
        _ = data.decoded()
    var quoted = XMLLexer("<!--\r\n&amp;--><![CDATA[\r&<]]>")
    assert_equal(quoted.next().value().decoded(), "\n&amp;")
    assert_equal(quoted.next().value().decoded(), "\n&<")


def test_declaration() raises:
    for s in [
        "<?xml version = '1.0' ?>",
        "<?xml\nversion=\"1.0\" encoding='UtF-8' standalone='yes'?>",
        "<?xml version='1.0' standalone=\"no\"?>",
    ]:
        var lexer = XMLLexer(s)
        assert_equal(lexer.next().value().kind, K.declaration)
        assert_false(Bool(lexer.next()))
    for s in [
        "<?xml ?>",
        "<?xml version='1.1'?>",
        "<?xml version='1.0' encoding='utf8'?>",
        "<?xml standalone='yes' version='1.0'?>",
        "<?xml version='1.0'version='1.0'?>",
        "<?xml version='1.0' standalone='true'?>",
        "<?xml version='1.0' extra='x'?>",
        "<?xml version='1.0'",
    ]:
        _fail(s, 0, XMLError.declaration(0))


def test_names_and_delimiters() raises:
    for name in [
        "_",
        "a.b:c-0",
        "é́",
        "Узел",
        "v·3",
        "a\u203f",
        "\u200d",
        "λ🚆",
        "日本語",
    ]:
        var source = String("<", name, "/>")
        var lexer = XMLLexer(source)
        assert_equal(lexer.next().value().name, name)
        assert_equal(lexer.next().value().kind, K.empty_end)
    for cp in [
        0xB7,
        0xD7,
        0xF7,
        0x300,
        0x36F,
        0x37E,
        0x200B,
        0x203F,
        0x3000,
        0xF0000,
    ]:
        _fail(String("<", chr(cp), "/>"), 0, XMLError.syntax(1))
    for n in range(130):
        var fill = String("z") * n
        var doc = String(
            "p",
            fill,
            "<n k='",
            fill,
            "/>",
            fill,
            "'>",
            fill,
            "<![CDATA[",
            fill,
            "]]]></n>",
        )
        var lexer = XMLLexer(doc[byte=1:])
        if n:
            assert_equal(lexer.next[64]().value().raw, fill)
        _ = lexer.next()
        assert_equal(lexer.next[64]().value().raw, String(fill, "/>", fill))
        _ = lexer.next()
        if n:
            assert_equal(lexer.next[64]().value().raw, fill)
        assert_equal(lexer.next[64]().value().raw, String(fill, "]"))
        assert_equal(lexer.next[64]().value().kind, K.closing)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
