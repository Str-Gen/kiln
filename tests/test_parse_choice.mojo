from std.testing import TestSuite, assert_equal, assert_true, assert_false
from datastructures import (
    ByteLiteral,
    ByteBetween,
    ByteClass,
    ParseExpectation,
    byte_first,
    byte_then,
    parse_all,
    parse_prefix,
    parse_next,
)


def test_ordered_commit() raises:
    var first = byte_first(ByteLiteral("a"), ByteLiteral("ab"))
    assert_equal(parse_prefix(first, "ab").offset, 1)
    assert_false(parse_all(first, "ab"))
    assert_false(parse_all(byte_then(first^, ByteLiteral("!")), "ab!"))
    var opposite = byte_first(ByteLiteral("ab"), ByteLiteral("a"))
    assert_true(parse_all(opposite, "ab"))
    assert_true(parse_all(opposite, "a"))
    assert_equal(
        parse_prefix(byte_first(ByteLiteral(""), ByteLiteral("a")), "a").offset,
        0,
    )


def test_rollback_and_failure_position() raises:
    var left = byte_then(ByteLiteral("ab"), ByteBetween(48, 57))
    var right = byte_then(ByteLiteral("abc"), ByteClass("XY"))
    var grammar = byte_first(left^, right^)
    var cursor = 1
    var miss = parse_next(cursor, grammar, ".abcZ")
    assert_false(miss)
    assert_equal(cursor, 1)
    assert_equal(miss.offset, 4)
    assert_equal(miss.expected, ParseExpectation.byte_set)
    assert_true(parse_next(cursor, grammar, ".abcX"))
    assert_equal(cursor, 5)
    var tied = parse_prefix(grammar, "ab?")
    assert_equal(tied.offset, 2)
    assert_equal(tied.expected, ParseExpectation.byte_range)
    var p = byte_first(ByteLiteral("long"), ByteClass("i"))
    assert_equal(parse_prefix(p, "lon").offset, 3)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
