"""Exercise DOT byte offsets, keyword quoting, tails and failed reads."""

from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import DOTLexer, DOTTokenKind, DOTError

comptime K = DOTTokenKind


def test_identifiers() raises:
    var text = String(' #top\nStRiCt digraph "graph" { α_0 -> -.5 [A=7.]; }')
    var cursor = DOTLexer(text)
    var keys: List[K] = [
        K.strict,
        K.digraph,
        K.identifier,
        K.left_brace,
        K.identifier,
        K.arrow,
        K.identifier,
        K.left_bracket,
        K.identifier,
        K.equal,
        K.identifier,
        K.right_bracket,
        K.semicolon,
        K.right_brace,
    ]
    var values: List[String] = [
        "StRiCt",
        "digraph",
        "graph",
        "{",
        "α_0",
        "->",
        "-.5",
        "[",
        "A",
        "=",
        "7.",
        "]",
        ";",
        "}",
    ]
    for i in range(len(keys)):
        var token = cursor.next()
        assert_equal(token.kind, keys[i])
        assert_equal(token.value, values[i])
        var raw = text[byte = token.start : token.end]
        if i == 2:
            assert_equal(String(raw), String('"graph"'))
        else:
            assert_equal(String(raw), values[i])
    for _ in range(2):
        var end = cursor.next()
        assert_equal(end.kind, K.end)
        assert_equal(end.start, text.byte_length())
        assert_equal(end.end, end.start)


def _width[w: Int]() raises:
    for pad in range(131):
        var body = String("z") * pad + "🌟"
        var text = String('  "') + body + '\\"//x/*" /* + */ + "\\N\\\nβ"\t-- n'
        var cursor = DOTLexer(text)
        var clone = cursor.copy()
        var tok = cursor.next[w]()
        assert_equal(tok.kind, K.identifier)
        assert_equal(tok.value, body + '"//x/*\\Nβ')
        assert_equal(tok.start, 2)
        assert_equal(tok.end, text.byte_length() - 5)
        assert_equal(cursor.next[w]().kind, K.dash)
        assert_equal(cursor.next[w]().value, String("n"))
        assert_equal(clone.next().value, tok.value)
        var broken = String('"') + body + "\\"
        var bad = DOTLexer(broken)
        with assert_raises(error=DOTError.unterminated_string(0)):
            _ = bad.next[w]()


def test_escaped_quotes_and_tails() raises:
    comptime for w in [1, 2, 4, 8, 16, 32, 64]:
        _width[w]()


def test_keywords_and_comments() raises:
    var c = DOTLexer(
        '/*α*/GRAPH// next\nNoDe EDGE SUBGRAPH "s"+"trict", _0 0 .1 -2.0 ""'
    )
    for k in [K.graph, K.node, K.edge, K.subgraph]:
        assert_equal(c.next().kind, k)
    var token = c.next()
    assert_equal(token.kind, K.identifier)
    assert_equal(token.value, String("strict"))
    assert_equal(c.next().kind, K.comma)
    var names: List[String] = ["_0", "0", ".1", "-2.0", ""]
    for value in names:
        assert_equal(c.next().value, value)
    assert_equal(c.next().kind, K.end)
    var blank = DOTLexer(" // line")
    assert_equal(blank.next().start, 8)


def test_errors_repeat() raises:
    for s in ["  .", "  -", "  +", "  /", "  <", "  -."]:
        var c = DOTLexer(s)
        for _ in range(2):
            with assert_raises(error=DOTError.syntax(2)):
                _ = c.next()
    var block = DOTLexer(" /*closed*/ /*")
    with assert_raises(error=DOTError.unterminated_comment(12)):
        _ = block.next()
    var bad = DOTLexer('"x" + name')
    with assert_raises(error=DOTError.syntax(6)):
        _ = bad.next()


def test_dense_concatenation_and_long_comment() raises:
    var text = String("/*") + String("*") * 131071 + "/ "
    text += String('"δ" + ') * 20000 + '"β"'
    var c = DOTLexer(text)
    var d = c.copy()
    var value = c.next[64]()
    assert_equal(value.value, String("δ") * 20000 + "β")
    assert_equal(value.end, text.byte_length())
    assert_equal(d.next().value, value.value)
    assert_equal(c.next[64]().kind, K.end)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
