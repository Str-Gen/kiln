from std.collections import Span
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    ByteClass,
    ByteLiteral,
    ByteParserError,
    parse_replace,
)


def test_literal_overlap_and_empty() raises:
    var s = String("aaaaa")
    var p = ByteLiteral("aa")
    var output = parse_replace(p, s, "XY!")
    assert_equal(String(from_utf8=Span(output)), s.replace("aa", "XY!"))
    output = parse_replace(p, s, "b", first_only=True)
    assert_equal(String(from_utf8=Span(output)), "baaa")
    output = parse_replace(ByteLiteral(""), "ab", ".")
    assert_equal(String(from_utf8=Span(output)), ".a.b.")
    output = parse_replace(ByteLiteral(""), "", "yes")
    assert_equal(String(from_utf8=Span(output)), "yes")
    output = parse_replace(p, s, "")
    assert_equal(String(from_utf8=Span(output)), "a")


def test_binary_overlap_and_exact_limit() raises:
    var raw: List[UInt8] = [1, 0, 2, 255, 0, 9]
    var p = ByteLiteral("\x00")
    var got = parse_replace(p, Span(raw), Span(raw)[2:4], limit=8)
    var expected: List[UInt8] = [1, 2, 255, 2, 255, 2, 255, 9]
    assert_equal(got, expected)
    raw[3] = 0
    assert_equal(got, expected)
    for limit in [-1, 0, 8]:
        with assert_raises[ByteParserError]():
            _ = parse_replace(p, Span(raw), Span(raw)[2:4], limit=limit)
    with assert_raises[ByteParserError]():
        _ = parse_replace(p, "abc", "", limit=2)
    assert_equal(len(parse_replace(ByteClass("a"), "aaa", "", limit=0)), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
