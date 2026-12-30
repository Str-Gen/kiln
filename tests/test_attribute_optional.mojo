"""A missing attribute differs from both an empty hit and parser failure."""
from std.collections import ImmSpan
from std.memory import OwnedPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import (
    ByteLiteral,
    ByteBetween,
    ByteDecoder,
    ByteParserError,
    ByteRange,
    ByteParse,
    byte_capture,
    attribute_sequence,
    attribute_optional,
    parse_attribute,
    parse_attribute_next,
    ParseExpectation,
    byte_repeat,
)


@fieldwise_init
struct _Value(ByteDecoder):
    comptime Value = OwnedPointer[Int]

    def decode(
        self, data: ImmSpan[UInt8, _], hit: ByteRange
    ) raises ByteParserError -> OwnedPointer[Int]:
        return OwnedPointer(Int(data[hit.start]))


def test_nested_empty_and_absent() raises:
    var parser = attribute_optional(byte_capture(ByteLiteral("x")))
    var absent = parse_attribute(parser, "", entire=True)
    assert_true(absent)
    assert_true(Bool(absent.value))
    assert_false(Bool(absent.value.value()))
    var empty = attribute_optional(byte_capture(ByteLiteral("")))
    var zero = parse_attribute(empty, "", entire=True)
    assert_equal(zero.value.value().value(), ByteRange(0, 0))
    var twice = attribute_optional(parser^)
    var missing = parse_attribute(twice, "?")
    assert_true(Bool(missing.value.value()))
    assert_false(Bool(missing.value.value().value()))
    var present = parse_attribute(twice, "x")
    assert_equal(present.value.value().value().value(), ByteRange(0, 1))
    var cursor = 1
    var full = parse_attribute_next(cursor, twice, "ax!", entire=True)
    assert_false(full)
    assert_equal(full.result, ByteParse(2, ParseExpectation.end_of_input))
    assert_false(Bool(full.value))
    assert_equal(cursor, 1)


def test_partial_miss_and_greed() raises:
    var parser = attribute_sequence(
        attribute_optional(byte_capture(ByteLiteral("xy"))),
        byte_capture(ByteLiteral("x")),
    )
    var cursor = 1
    var back = parse_attribute_next(cursor, parser, "ax", entire=True)
    assert_equal(cursor, 2)
    assert_false(Bool(back.value.value()[0]))
    assert_equal(back.value.value()[1], ByteRange(1, 2))
    cursor = 0
    var fail = parse_attribute_next(cursor, parser, "xy")
    assert_equal(fail.result, ByteParse(2, ParseExpectation.literal))
    assert_false(Bool(fail.value))
    assert_equal(cursor, 0)
    var ok = parse_attribute_next(cursor, parser, "xyx")
    assert_equal(ok.value.value()[0].value(), ByteRange(0, 2))
    assert_equal(ok.value.value()[1], ByteRange(2, 3))
    assert_equal(cursor, 3)


def test_errors_and_move_only() raises:
    var grammar = attribute_optional(byte_capture(byte_repeat(ByteLiteral(""))))
    var cursor = 0
    with assert_raises(error=ByteParserError.no_progress):
        _ = parse_attribute_next(cursor, grammar, "")
    assert_equal(cursor, 0)
    var one = attribute_optional(byte_capture(ByteBetween(48, 57), _Value()))
    var input = List[UInt8]()
    for i in range(256):
        input.append(UInt8(i))
    var seen = ImmSpan(input)
    for i in range(len(input) + 1):
        cursor = i
        var item = parse_attribute_next(cursor, one, seen)
        var field = item.value.take()
        var hit = 48 <= i and i <= 57
        assert_equal(Bool(field), hit)
        assert_equal(cursor, i + Int(hit))
        if hit:
            var v = field.take()
            assert_equal(v[], i)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
