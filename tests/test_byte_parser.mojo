from std.collections import Span, ImmSpan
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import (
    ByteParser,
    ByteParse,
    ByteParserError,
    ParseExpectation,
    ByteBetween,
    ByteClass,
    ByteLiteral,
    byte_repeat,
    byte_first,
    byte_then,
    parse_prefix,
    parse_all,
    parse_next,
)


def test_literal_position_and_full_input() raises:
    var p = ByteLiteral("a\x00é")
    assert_true(parse_all(p, "!a\x00é", 1))
    assert_equal(parse_prefix(p, "!a\x00éé", 1).offset, 5)
    var end = parse_all(p, "!a\x00éé", 1)
    assert_false(end)
    assert_equal(end.offset, 5)
    assert_equal(end.expected, ParseExpectation.end_of_input)
    var miss = parse_prefix(p, "a\x00à")
    assert_equal(miss.offset, 3)
    assert_equal(miss.expected, ParseExpectation.literal)
    assert_equal(parse_prefix(p, "a").offset, 1)
    assert_true(parse_all(ByteLiteral(""), ""))
    assert_true(parse_prefix(ByteLiteral(""), "abc", 3))
    assert_false(parse_all(ByteLiteral(""), "abc"))
    for offset in [-1, 4, Int.max]:
        with assert_raises[ByteParserError]():
            _ = parse_prefix(p, "abc", offset)


def test_bytes_and_owned_patterns() raises:
    var raw: List[UInt8] = [0, 3, 5, 5, 255]
    var p = ByteClass(Span(raw))
    var q = ByteLiteral(Span(raw))
    raw[0] = 4
    assert_false(parse_all(q, Span(raw)))
    raw[0] = 0
    assert_true(parse_all(q, Span(raw)))
    var r = ByteBetween(11, 243)
    for i in range(256):
        var value: List[UInt8] = [17, UInt8(i)]
        assert_equal(Bool(parse_all(r, Span(value), 1)), 11 <= i <= 243)
        assert_equal(
            Bool(parse_all(p, Span(value), 1)),
            i == 0 or i == 3 or i == 5 or i == 255,
        )
    assert_false(parse_prefix(p, ""))
    assert_false(parse_prefix(ByteClass(""), "q"))
    assert_true(parse_all(ByteBetween(90, 90), "Z"))
    with assert_raises[ByteParserError]():
        _ = ByteBetween(2, 1)


@fieldwise_init
struct Invalid(ByteParser):
    var offset: Int

    def step(
        self, data: ImmSpan[UInt8, _], start: Int
    ) raises ByteParserError -> ByteParse:
        return ByteParse(self.offset)


def test_invalid_extension() raises:
    var cursor = 1
    for i in [-1, 0, 3]:
        with assert_raises[ByteParserError]():
            _ = parse_next(cursor, Invalid(i), "ab")
        assert_equal(cursor, 1)


def test_invalid_nested_child() raises:
    var cursor = 0
    var seq = byte_then(ByteLiteral("a"), Invalid(0))
    with assert_raises[ByteParserError]():
        _ = parse_next(cursor, seq, "a")
    assert_equal(cursor, 0)
    var alt = byte_first(Invalid(2), ByteLiteral("a"))
    with assert_raises[ByteParserError]():
        _ = parse_next(cursor, alt, "a")
    assert_equal(cursor, 0)
    assert_true(parse_all(byte_first(ByteLiteral("a"), Invalid(-1)), "a"))
    assert_true(parse_all(byte_repeat(Invalid(-1), maximum=0), ""))
    var cls = ByteClass("AX")
    var mask = cls.matches[4](SIMD[.uint8, 4](65, 66, 87, 88))
    assert_true(mask[0] and mask[3])
    assert_false(mask[1] or mask[2])


def _scan[width: Int]() raises:
    for size in [0, 1, 7, 8, 15, 16, 31, 32, 63, 64, 65, 127, 129, 257, 517]:
        var raw = List[UInt8](length=size + 3, fill=55)
        var literal = ByteLiteral[width](Span(raw)[2 : 2 + size])
        var digits = byte_repeat[width](ByteBetween(48, 57), minimum=size)
        var members = byte_repeat[width](ByteClass("79"), maximum=size // 2)
        for i in range(size + 1):
            raw[1 + i] = 254
            var data = Span(raw)[1 : 1 + size]
            var a = parse_prefix(literal, data)
            var b = parse_all(digits, data)
            assert_equal(a.offset, i)
            assert_equal(b.offset, i)
            assert_equal(Bool(a), i == size)
            assert_equal(Bool(b), i == size)
            assert_equal(parse_prefix(members, data).offset, min(i, size // 2))
            raw[1 + i] = 55


def test_unaligned_and_every_tail() raises:
    _scan[1]()
    _scan[8]()
    _scan[16]()
    _scan[32]()
    _scan[64]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
