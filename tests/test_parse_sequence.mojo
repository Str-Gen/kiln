from std.collections import ImmSpan
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import (
    ByteParser,
    ByteParserError,
    ByteParse,
    ByteClass,
    ByteLiteral,
    ByteBetween,
    ParseExpectation,
    byte_then,
    parse_all,
    parse_prefix,
    parse_next,
)


def test_atomic_success_or_failure() raises:
    var token = byte_then(ByteLiteral("ab"), ByteBetween(48, 57))
    var text = "!ab0ab7ab/"
    var cursor = 1
    assert_true(parse_next(cursor, token, text))
    assert_equal(cursor, 4)
    assert_true(parse_next(cursor, token, text.as_bytes()))
    assert_equal(cursor, 7)
    var failed = parse_next(cursor, token, text)
    assert_false(failed)
    assert_equal(failed.offset, 9)
    assert_equal(failed.expected, ParseExpectation.byte_range)
    assert_equal(cursor, 7)
    cursor = -1
    with assert_raises[ByteParserError]():
        _ = parse_next(cursor, token, text)
    assert_equal(cursor, -1)


def test_nested_and_partial_prefixes() raises:
    var grammar = byte_then(
        byte_then(ByteLiteral("A"), ByteClass("BC")), ByteLiteral("!!")
    )
    assert_true(parse_all(grammar, "AB!!"))
    assert_true(parse_all(grammar, "AC!!"))
    var text = "AC!!"
    for i in range(4):
        var failure = parse_prefix(grammar, text.as_bytes()[:i])
        assert_false(failure)
        assert_equal(failure.offset, i)
    assert_true(parse_all(byte_then(ByteLiteral(""), ByteLiteral("")), ""))


@fieldwise_init
struct Stop(ByteParser):
    def step(
        self, data: ImmSpan[UInt8, _], start: Int
    ) raises ByteParserError -> ByteParse:
        raise ByteParserError.invalid_result


def test_short_circuit() raises:
    var cursor = 0
    var grammar = byte_then(ByteLiteral("ab"), Stop())
    assert_false(parse_next(cursor, grammar, "a"))
    with assert_raises[ByteParserError]():
        _ = parse_next(cursor, grammar, "ab")
    assert_equal(cursor, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
