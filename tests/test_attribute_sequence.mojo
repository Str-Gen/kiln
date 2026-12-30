"""Tuple types, branch transaction boundaries and exact lifetime checks."""
from std.collections import ImmSpan
from std.memory import ArcPointer, OwnedPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import (
    ByteBetween,
    ByteLiteral,
    ByteDecoder,
    ByteParserError,
    ByteParse,
    ByteRange,
    ParseExpectation,
    byte_capture,
    attribute_sequence,
    attribute_first,
    parse_attribute,
    parse_attribute_next,
    parse_all,
)
from lifetime_probe import LifetimeProbe


@fieldwise_init
struct _Value(ByteDecoder):
    comptime Value = OwnedPointer[Int]

    def decode(
        self, data: ImmSpan[UInt8, _], hit: ByteRange
    ) raises ByteParserError -> OwnedPointer[Int]:
        return OwnedPointer(Int(data[hit.start]))


@fieldwise_init
struct _Track(ByteDecoder):
    comptime Value = LifetimeProbe
    var id: Int
    var drops: ArcPointer[List[Int]]
    var events: ArcPointer[List[Int]]

    def decode(
        self, data: ImmSpan[UInt8, _], hit: ByteRange
    ) raises ByteParserError -> LifetimeProbe:
        self.events[].append(self.id)
        if self.id == 4:
            raise ByteParserError.too_large
        return LifetimeProbe(self.id, self.drops, ArcPointer(0))


def test_nested_and_empty() raises:
    var empty = attribute_sequence()
    var e = parse_attribute(empty, "", entire=True)
    assert_true(e)
    assert_equal(len(e.value.value()), 0)
    var single = attribute_sequence(byte_capture(ByteLiteral("")))
    var parser = attribute_sequence(
        byte_capture(ByteLiteral("a"), _Value()),
        single^,
        byte_capture(ByteLiteral("=")),
        byte_capture(ByteBetween(48, 57), _Value()),
    )
    var got = parse_attribute(parser, "a=3", entire=True)
    var tuple = got.value.take()
    assert_equal(tuple[0][], 97)
    assert_equal(tuple[1][0], ByteRange(1, 1))
    assert_equal(tuple[2], ByteRange(1, 2))
    assert_equal(tuple[3][], 51)
    assert_true(parse_all(parser, "a=4"))


def test_move_only_rollback() raises:
    var drops = ArcPointer(List[Int](length=5, fill=0))
    var events = ArcPointer(List[Int]())
    var left = attribute_sequence(
        byte_capture(ByteLiteral("a"), _Track(0, drops, events)),
        byte_capture(ByteLiteral("b"), _Track(1, drops, events)),
    )
    var right = attribute_sequence(
        byte_capture(ByteLiteral("a"), _Track(2, drops, events)),
        byte_capture(ByteLiteral("c"), _Track(3, drops, events)),
    )
    var either = attribute_first(left^, right^)
    var cursor = 1
    var miss = parse_attribute_next(cursor, either, ".ad")
    assert_false(miss)
    assert_false(Bool(miss.value))
    assert_equal(cursor, 1)
    assert_equal(events[], [0, 2])
    assert_equal(drops[], [1, 0, 1, 0, 0])
    var ok = parse_attribute_next(cursor, either, ".ac")
    assert_equal(cursor, 3)
    assert_equal(events[], [0, 2, 0, 2, 3])
    assert_equal(drops[], [2, 0, 1, 0, 0])
    var pair = ok.value.take()
    assert_equal(pair[0].id, 2)
    assert_equal(pair[1].id, 3)
    assert_equal(drops[], [2, 0, 2, 1, 0])
    var failed = attribute_sequence(
        byte_capture(ByteLiteral("a"), _Track(1, drops, events)),
        byte_capture(ByteLiteral("b"), _Track(4, drops, events)),
    )
    var combined = attribute_first(failed^, either^)
    cursor = 0
    with assert_raises(error=ByteParserError.too_large):
        _ = parse_attribute_next(cursor, combined, "ab")
    assert_equal(cursor, 0)
    assert_equal(events[], [0, 2, 0, 2, 3, 1, 4])
    assert_equal(drops[], [2, 1, 2, 1, 0])


def test_failure_priority() raises:
    var parser = attribute_first(
        byte_capture(ByteBetween(48, 57)), byte_capture(ByteLiteral("abcd"))
    )
    assert_equal(
        parse_attribute(parser, "?").result,
        ByteParse(0, ParseExpectation.byte_range),
    )
    assert_equal(
        parse_attribute(parser, "abc").result,
        ByteParse(3, ParseExpectation.literal),
    )
    var greedy = attribute_first(
        byte_capture(ByteLiteral("a")), byte_capture(ByteLiteral("ab"))
    )
    assert_equal(
        parse_attribute(greedy, "ab", entire=True).result,
        ByteParse(1, ParseExpectation.end_of_input),
    )


def test_model() raises:
    var grammar = attribute_sequence(
        byte_capture(ByteBetween(48, 57)),
        byte_capture(ByteLiteral(",")),
        byte_capture(ByteBetween(65, 90)),
        byte_capture(ByteLiteral("=")),
        byte_capture(ByteBetween(48, 57)),
    )
    var alphabet = StringSpan("0,A=x")
    for code in range(3125):
        var input = String("!")
        var x = code
        for _ in range(5):
            var i = x % 5
            input.write(alphabet[byte = i : i + 1])
            x //= 5
        var cursor = 1
        var r = parse_attribute_next(cursor, grammar, input)
        var ok = input == "!0,A=0"
        assert_equal(Bool(r), ok)
        assert_equal(cursor, 6 if ok else 1)
        if ok:
            comptime for j in range(5):
                assert_equal(r.value.value()[j], ByteRange(j + 1, j + 2))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
