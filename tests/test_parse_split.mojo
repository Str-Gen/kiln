from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    ByteRange,
    ByteLiteral,
    ByteClass,
    ByteParserError,
    byte_repeat,
    parse_split,
)


def test_adjacent_leading_and_trailing() raises:
    var p = ByteLiteral("::")
    var s = "::aa::::b::"
    var expected = s.split("::")
    var actual = parse_split(p, s)
    assert_equal(len(actual), 5)
    for i in range(len(actual)):
        var f = actual[i]
        assert_equal(
            String(from_utf8=s.as_bytes()[f.start : f.stop]),
            String(expected[i]),
        )
    assert_equal(len(parse_split(p, "")), 0)
    assert_equal(parse_split(p, "abc")[0], ByteRange(0, 3))
    assert_equal(parse_split(p, "::")[1], ByteRange(2, 2))


def test_empty_separator_and_runs() raises:
    var fields = parse_split(ByteLiteral(""), "ab")
    assert_equal(len(fields), 4)
    assert_equal(fields[0], ByteRange(0, 0))
    assert_equal(fields[1], ByteRange(0, 1))
    assert_equal(fields[2], ByteRange(1, 2))
    assert_equal(fields[3], ByteRange(2, 2))
    var sep = byte_repeat(ByteClass(" \t"), minimum=1)
    var split = parse_split(sep, "\ta   b  ".as_bytes())
    assert_equal(len(split), 4)
    assert_equal(split[1], ByteRange(1, 2))
    assert_equal(split[2], ByteRange(5, 6))
    with assert_raises[ByteParserError]():
        _ = parse_split(byte_repeat(ByteLiteral("")), "a")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
