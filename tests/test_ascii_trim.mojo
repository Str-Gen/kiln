from std.testing import TestSuite, assert_equal
from std.collections import ImmSpan
from datastructures import (
    BytePredicate,
    ASCIIWhitespace,
    trim_ascii,
    trim_ascii_left,
    trim_ascii_right,
)


struct EdgeMarker(BytePredicate):
    @staticmethod
    def matches[
        width: Int
    ](c: SIMD[DType.uint8, width]) -> SIMD[DType.bool, width]:
        return c.eq(0) | c.eq(255) | c.eq(46)


def _space(c: UInt8) -> Bool:
    return c == 32 or c == 9 or c == 10 or c == 11 or c == 12 or c == 13


def _check(data: ImmSpan[UInt8, _]) raises:
    var a = 0
    var b = len(data)
    while a < len(data) and _space(data[a]):
        a += 1
    while b and _space(data[b - 1]):
        b -= 1
    comptime for width in [1, 8, 16, 32, 64]:
        var left = trim_ascii_left[width](data)
        var right = trim_ascii_right[width](data)
        var both = trim_ascii[width](data)
        assert_equal(len(left), len(data) - a)
        assert_equal(len(right), b)
        assert_equal(len(both), max(0, b - a))
        for i in range(len(both)):
            assert_equal(both[i], data[a + i])
        if len(left):
            assert_equal(left[0], data[a])
        if b:
            assert_equal(right[b - 1], data[b - 1])


def test_exhaustive_alphabet() raises:
    for i in range(256):
        var c = UInt8(i)
        var bytes: List[UInt8] = [32, c, 1, 32, 9, 10, 1, c, 32]
        _check(bytes)
        assert_equal(Bool(ASCIIWhitespace.matches[1](c)), _space(c))


def test_unaligned_and_truncated_blocks() raises:
    var data = List[UInt8](length=301, fill=32)
    for i in range(len(data)):
        data[i] = UInt8(9 + i % 5)
    for offset in range(16):
        for size in range(130):
            _check(Span(data)[offset : offset + size])
            var a = offset + size
            var b = 299 - size
            data[a] = 0
            data[b] = 128
            _check(Span(data)[offset:300])
            data[a] = 32
            data[b] = 32


def test_standard_library_common_cases() raises:
    for value in [
        "",
        "a",
        "  \t\r\n",
        " whitespace \t text ",
        "\tπ\t",
        " \0 ",
        "\tA \r\n",
    ]:
        var s = StringSpan(value)
        var both = trim_ascii[8](s.as_bytes())
        var left = trim_ascii_left[8](s.as_bytes())
        var right = trim_ascii_right[8](s.as_bytes())
        # SAFETY: input is valid UTF-8 and only ASCII bytes are removed.
        assert_equal(StringSpan(unsafe_from_utf8=both), s.strip())
        assert_equal(StringSpan(unsafe_from_utf8=left), s.lstrip())
        assert_equal(StringSpan(unsafe_from_utf8=right), s.rstrip())


def test_origin_and_custom_predicate() raises:
    var block = List[UInt8](length=134, fill=255)
    block[65] = 0
    block[66] = 1
    block[67] = 46
    block[68] = 2
    var center = trim_ascii[32, EdgeMarker](Span(block))
    assert_equal(len(center), 3)
    assert_equal(center[1], UInt8(46))
    center[2] = 3
    assert_equal(block[68], UInt8(3))
    assert_equal(len(trim_ascii[16](Span(block))), 134)
    assert_equal(len(trim_ascii_right[64, EdgeMarker](Span(block))), 69)
    assert_equal(len(trim_ascii_left[1, EdgeMarker](Span(block))), 68)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
