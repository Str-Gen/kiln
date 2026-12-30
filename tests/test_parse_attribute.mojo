"""Owned attributes, scalar overlap, invalid results and cursor transaction."""
from std.collections import ImmSpan
from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import (
    AttributeParser,
    AttributeResult,
    ByteDecoder,
    ByteLiteral,
    ByteParse,
    ByteParserError,
    ByteRange,
    ByteBetween,
    ParseExpectation,
    byte_repeat,
    byte_capture,
    parse_attribute,
    parse_attribute_next,
    parse_prefix,
    parse_all,
)
from lifetime_probe import LifetimeProbe


@fieldwise_init
struct _Track(ByteDecoder):
    comptime Value = LifetimeProbe
    var drops: ArcPointer[List[Int]]
    var moves: ArcPointer[Int]
    var calls: ArcPointer[Int]

    def decode(
        self, data: ImmSpan[UInt8, _], hit: ByteRange
    ) raises ByteParserError -> LifetimeProbe:
        self.calls[] += 1
        if data[hit.start] == 98:
            raise ByteParserError.too_large
        return LifetimeProbe(hit.start, self.drops, self.moves)


def test_lifetimes_and_rollback() raises:
    var drops = ArcPointer(List[Int](length=4, fill=0))
    var calls = ArcPointer(0)
    var parser = byte_capture(
        ByteBetween(97, 98), _Track(drops, ArcPointer(0), calls)
    )
    var cursor = 1
    var miss = parse_attribute_next(cursor, parser, "x?")
    assert_false(miss)
    assert_false(Bool(miss.value))
    assert_equal(miss.result, ByteParse(1, ParseExpectation.byte_range))
    assert_equal(calls[], 0)
    var short = parse_attribute_next(cursor, parser, "xaa", entire=True)
    assert_equal(short.result, ByteParse(2, ParseExpectation.end_of_input))
    assert_false(Bool(short.value))
    assert_equal(drops[][1], 1)
    assert_equal(cursor, 1)
    with assert_raises(error=ByteParserError.too_large):
        _ = parse_attribute_next(cursor, parser, "xb")
    assert_equal(cursor, 1)
    var hit = parse_attribute_next(cursor, parser, "xa")
    assert_equal(cursor, 2)
    assert_true(hit)
    var value = hit.value.take()
    assert_false(Bool(hit.value))
    assert_equal(drops[][1], 1)
    assert_equal(value.id, 1)
    assert_equal(drops[][1], 2)
    assert_equal(calls[], 3)


@fieldwise_init
struct _Invalid(AttributeParser):
    comptime Attribute = Int
    var mode: Int

    def read(
        self, data: ImmSpan[UInt8, _], start: Int
    ) raises ByteParserError -> AttributeResult[Int]:
        if self.mode == 0:
            return AttributeResult[Int].match(start - 1, 0)
        if self.mode == 1:
            return AttributeResult[Int].miss(
                ByteParse(len(data) + 1, ParseExpectation.custom)
            )
        if self.mode == 2:
            return AttributeResult[Int].miss(ByteParse(start))
        var bad = AttributeResult[Int].match(start, 0)
        bad.result.expected = ParseExpectation.literal
        return bad^


def test_invalid() raises:
    for mode in range(4):
        var cursor = 1
        with assert_raises(error=ByteParserError.invalid_result):
            _ = parse_attribute_next(cursor, _Invalid(mode), "xyz")
        assert_equal(cursor, 1)
        with assert_raises(error=ByteParserError.invalid_result):
            _ = parse_prefix(_Invalid(mode), "xyz", 1)
    for start in [-1, 4]:
        with assert_raises(error=ByteParserError.invalid_start):
            _ = parse_attribute(_Invalid(0), "xyz", start)


def _runs[width: Int]() raises:
    var recognizer = byte_repeat[1](ByteBetween(48, 57), minimum=1, maximum=111)
    var parser = byte_capture(
        byte_repeat[width](ByteBetween(48, 57), minimum=1, maximum=111)
    )
    for n in range(140):
        var offset = n % 65
        var doc = String(String("z") * offset, String("1") * n, "\0!")
        var data = doc.as_bytes()
        var got = parse_attribute(parser, data, offset)
        assert_equal(got.result, parse_prefix(recognizer, data, offset))
        assert_equal(
            parse_all(parser, data, offset), parse_all(recognizer, data, offset)
        )
        if n:
            var expected = ByteRange(offset, offset + min(n, 111))
            assert_equal(got.value.value(), expected)
            assert_equal(
                data[expected.start : expected.stop],
                (String("1") * min(n, 111)).as_bytes(),
            )
        else:
            assert_false(Bool(got.value))


def test_raw_ranges() raises:
    comptime for width in [1, 8, 16, 32, 64]:
        _runs[width]()
    var empty = byte_capture(ByteLiteral(""))
    assert_equal(
        parse_attribute(empty, "", entire=True).value.value(), ByteRange(0, 0)
    )
    var parser = byte_capture(ByteLiteral("é\0"))
    var source = String("🙂é\0")
    var res = parse_attribute(parser, source, 4, entire=True)
    source.resize(0)
    assert_equal(res.value.value(), ByteRange(4, 7))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
