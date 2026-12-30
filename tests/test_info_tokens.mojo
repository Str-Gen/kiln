"""INFO token boundaries, origin, offset errors and SIMD tails."""
from std.testing import TestSuite, assert_equal, assert_true, assert_false
from datastructures import INFOLexer, INFOTokenKind, INFOError


def test_fixtures() raises:
    var input = String(' ;head\r\n\t{a{b "hé;\\"" \\ ; skip\r\n\n""} ; final')
    var cursor = INFOLexer(StringSpan(input))
    var open = cursor.next().value()
    assert_equal(open.kind, INFOTokenKind.opening)
    assert_equal(open.start, 9)
    assert_equal(open.end, 10)
    assert_equal(open.line, 2)
    var copy = cursor.copy()
    var word = cursor.next().value()
    assert_equal(word.raw, "a{b")
    assert_equal(word.kind, INFOTokenKind.word)
    assert_equal(word.continuation, -1)
    var quoted = cursor.next().value()
    assert_equal(quoted.kind, INFOTokenKind.quoted)
    assert_equal(quoted.raw, 'hé;\\"')
    assert_equal(quoted.start, 14)
    assert_equal(quoted.end, 22)
    assert_equal(quoted.continuation, 23)
    var empty = cursor.next().value()
    assert_equal(empty.line, 4)
    assert_equal(empty.raw.byte_length(), 0)
    assert_equal(empty.end - empty.start, 2)
    assert_equal(cursor.next().value().kind, INFOTokenKind.closing)
    assert_false(Bool(cursor.next()))
    assert_false(Bool(cursor.next()))
    assert_equal(copy.next().value().start, word.start)
    assert_equal(word.raw, input[byte=10:13])


def test_space_split() raises:
    var samples: List[String] = [
        "",
        "      ",
        "red  blue\t東京",
        "key value #part",
        "a\r\nb\tc",
    ]
    for s in samples:
        var raw = StringSpan(s)
        var lexer = INFOLexer(raw)
        for part in raw.split():
            var token = lexer.next().value()
            assert_equal(token.raw, part)
            assert_equal(raw[byte = token.start : token.end], part)
        assert_false(Bool(lexer.next()))


def _check_error[width: Int](s: StringSpan, expected: INFOError) raises:
    var it = INFOLexer(s)
    for _ in range(2):
        var caught = False
        try:
            while it.next[width]():
                pass
        except e:
            caught = True
            assert_equal(e, expected)
        assert_true(caught)


def _sweep[width: Int]() raises:
    for n in range(133):
        var a = String("x") * n
        var offset = n % 65
        var backing = String(
            String("p") * offset, ";", a, "\n", a, 'α "', a, '💡";'
        )
        var cursor = INFOLexer(backing[byte=offset:])
        var key = cursor.next[width]().value()
        assert_equal(key.raw, String(a, "α"))
        assert_equal(key.start, n + 2)
        assert_equal(key.end, n * 2 + 4)
        assert_equal(key.line, 2)
        var data = cursor.next[width]().value()
        assert_equal(data.raw, String(a, "💡"))
        assert_equal(data.end, backing.byte_length() - offset - 1)
        assert_false(Bool(cursor.next[width]()))
        _check_error[width](String(";", a, "\0"), INFOError.nul(n + 1))
        _check_error[width](String(a, "\0"), INFOError.nul(n))
        _check_error[width](
            String('"', a, "\\\n"), INFOError.unterminated(n + 2)
        )
        _check_error[width](String('"', a, "\\"), INFOError.unterminated(n + 2))
        _check_error[width](String('"', a, "\\\0"), INFOError.nul(n + 2))
        _check_error[width](
            String('"', a, '"\\ x'), INFOError.after_continuation(n + 4)
        )


def test_unaligned_and_errors() raises:
    comptime for p in range(7):
        _sweep[1 << p]()
    _check_error[16]('δ\r\n \t#include "x"', INFOError.directive(6))
    _check_error[2]('a "δ', INFOError.unterminated(5))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
