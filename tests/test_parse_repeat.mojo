from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import (
    ByteParserError,
    ByteLiteral,
    ByteBetween,
    ByteClass,
    ParseExpectation,
    byte_then,
    byte_repeat,
    parse_all,
    parse_prefix,
    parse_next,
)


def test_minimum_maximum() raises:
    var text = "123456789!"
    for lo in range(11):
        for hi in range(lo, 12):
            var p = byte_repeat(ByteBetween(48, 57), minimum=lo, maximum=hi)
            var cursor = 0
            var got = parse_next(cursor, p, text)
            assert_equal(Bool(got), lo <= 9)
            assert_equal(got.offset, min(9, hi))
            assert_equal(cursor, min(9, hi) if lo <= 9 else 0)
    assert_true(parse_all(byte_repeat(ByteClass("a")), ""))
    var x = byte_repeat(ByteLiteral("ab"), minimum=3)
    var result = parse_prefix(x, "ababa")
    assert_false(result)
    assert_equal(result.offset, 5)
    assert_equal(result.expected, ParseExpectation.literal)


def test_no_backtracking_and_nested() raises:
    var p = byte_then(byte_repeat(ByteLiteral("a")), ByteLiteral("a"))
    assert_false(parse_all(p, "aaa"))
    var pair = byte_then(ByteBetween(48, 57), ByteClass(",;"))
    var items = byte_repeat(pair^, minimum=1)
    assert_true(parse_all(items, "1,2;3,"))
    assert_equal(parse_prefix(items, "1,2;3").offset, 4)
    assert_equal(
        parse_prefix(byte_repeat(ByteLiteral("a")), "a" * 65537).offset, 65537
    )


def test_empty_and_bad_counts() raises:
    var cursor = 0
    var zero = byte_repeat(ByteLiteral(""), maximum=0)
    assert_true(parse_next(cursor, zero, ""))
    assert_equal(cursor, 0)
    for n in [1, Int.max]:
        var stalled = byte_repeat(ByteLiteral(""), maximum=n)
        with assert_raises[ByteParserError]():
            _ = parse_next(cursor, stalled, "")
    var nested = byte_repeat(byte_repeat(ByteLiteral("a")))
    with assert_raises[ByteParserError]():
        _ = parse_next(cursor, nested, "aa")
    assert_equal(cursor, 0)
    for lo in [-1, 3]:
        with assert_raises[ByteParserError]():
            _ = byte_repeat(ByteLiteral("hi"), minimum=lo, maximum=2)
    with assert_raises[ByteParserError]():
        _ = byte_repeat(ByteLiteral(""), maximum=-1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
