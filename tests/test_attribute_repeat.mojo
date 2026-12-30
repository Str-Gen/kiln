"""Greedy list attributes with independent byte oracles and drop accounting."""
from std.collections import ImmSpan
from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_true,
    assert_false,
    assert_equal,
    assert_raises,
)
from datastructures import (
    AttributeParser,
    ByteBetween,
    ByteClass,
    ByteLiteral,
    ByteParse,
    ByteDecoder,
    ByteParserError,
    ByteRange,
    ParseExpectation,
    byte_capture,
    attribute_sequence,
    attribute_repeat,
    attribute_optional,
    parse_attribute,
    parse_attribute_next,
)
from lifetime_probe import LifetimeProbe


def _check[
    P: AttributeParser
](
    parser: P,
    input: ImmSpan[UInt8, _],
    start: Int,
    size: Int,
    lo: Int,
    hi: Int,
    kind: ParseExpectation,
) raises:
    comptime assert P.Attribute == List[ByteRange]
    var cursor = start
    var read = parse_attribute_next(cursor, parser, input)
    if size < lo:
        assert_false(read)
        assert_equal(cursor, start)
        assert_false(Bool(read.value))
        assert_equal(read.result, ByteParse(start + size, kind))
        return
    var count = min(size, hi)
    assert_equal(cursor, start + count)
    ref spans = rebind[List[ByteRange]](read.value.value())
    assert_equal(len(spans), count)
    for i in range(count):
        assert_equal(spans[i], ByteRange(start + i, start + i + 1))


def _runs[width: Int]() raises:
    var bytes: List[UInt8] = [0, 128, 255]
    for lo in [0, 1, 7, 33]:
        for hi in [33, 69, Int.max]:
            var range_rule = attribute_repeat[width](
                byte_capture(ByteBetween(48, 57)), minimum=lo, maximum=hi
            )
            var set_rule = attribute_repeat[width](
                byte_capture(ByteClass(ImmSpan(bytes))), minimum=lo, maximum=hi
            )
            for n in range(133):
                var start = n % 65
                var a = List[UInt8](length=start + n, fill=55)
                var b = List[UInt8](length=start, fill=1)
                for i in range(n):
                    b.append(bytes[i % 3])
                if n % 2 == 0:
                    a.append(58)
                    b.append(1)
                _check(
                    range_rule,
                    ImmSpan(a),
                    start,
                    n,
                    lo,
                    hi,
                    ParseExpectation.byte_range,
                )
                _check(
                    set_rule,
                    ImmSpan(b),
                    start,
                    n,
                    lo,
                    hi,
                    ParseExpectation.byte_set,
                )


def test_runs() raises:
    comptime for width in [1, 8, 16, 32, 64]:
        _runs[width]()


@fieldwise_init
struct _Track(ByteDecoder):
    comptime Value = LifetimeProbe
    var drops: ArcPointer[List[Int]]
    var events: ArcPointer[List[Int]]

    def decode(
        self, data: ImmSpan[UInt8, _], hit: ByteRange
    ) raises ByteParserError -> LifetimeProbe:
        self.events[].append(hit.start)
        if data[hit.start] == 98:
            raise ByteParserError.too_large
        return LifetimeProbe(hit.start, self.drops, ArcPointer(0))


def test_projection_lifetimes() raises:
    var drops = ArcPointer(List[Int](length=5, fill=0))
    var events = ArcPointer(List[Int]())
    var parser = attribute_repeat[64](
        byte_capture(ByteBetween(97, 98), _Track(drops, events)),
        minimum=3,
        maximum=4,
    )
    var cursor = 0
    var fail = parse_attribute_next(cursor, parser, "aa!")
    assert_false(fail)
    assert_equal(cursor, 0)
    assert_equal(events[], [0, 1])
    assert_equal(drops[], [1, 1, 0, 0, 0])
    events[].clear()
    with assert_raises(error=ByteParserError.too_large):
        _ = parse_attribute_next(cursor, parser, "aaab")
    assert_equal(cursor, 0)
    assert_equal(events[], [0, 1, 2, 3])
    assert_equal(drops[], [2, 2, 1, 0, 0])
    events[].clear()
    var result = parse_attribute_next(cursor, parser, "aaaab")
    assert_equal(cursor, 4)
    assert_equal(events[], [0, 1, 2, 3])
    var list = result.value.take()
    assert_equal(len(list), 4)
    for i in range(4):
        assert_equal(list[i].id, i)
    list.clear()
    assert_equal(drops[], [3, 3, 2, 1, 0])


def test_nested_failure_boundary() raises:
    var pair = attribute_sequence(
        byte_capture(ByteLiteral("x")), byte_capture(ByteBetween(48, 57))
    )
    var parser = attribute_repeat(pair^, minimum=1)
    var cursor = 0
    var run = parse_attribute_next(cursor, parser, "x1x2x?")
    assert_equal(cursor, 4)
    ref items = run.value.value()
    assert_equal(len(items), 2)
    assert_equal(items[1][1], ByteRange(3, 4))
    cursor = 0
    var full = parse_attribute_next(cursor, parser, "x1x2x?", entire=True)
    assert_equal(full.result, ByteParse(4, ParseExpectation.end_of_input))
    assert_equal(cursor, 0)
    assert_false(Bool(full.value))


def test_bounds_and_empty_success() raises:
    with assert_raises(error=ByteParserError.invalid_count):
        _ = attribute_repeat(byte_capture(ByteLiteral("")), minimum=-1)
    with assert_raises(error=ByteParserError.invalid_count):
        _ = attribute_repeat(
            byte_capture(ByteLiteral("a")), minimum=3, maximum=2
        )
    var none = attribute_repeat(byte_capture(ByteLiteral("")), maximum=0)
    assert_equal(len(parse_attribute(none, "").value.value()), 0)
    var empty = attribute_repeat(byte_capture(ByteLiteral("")))
    with assert_raises(error=ByteParserError.no_progress):
        _ = parse_attribute(empty, "")
    var optional = attribute_repeat(
        attribute_optional(byte_capture(ByteLiteral("a")))
    )
    var cursor = 0
    with assert_raises(error=ByteParserError.no_progress):
        _ = parse_attribute_next(cursor, optional, "aaa")
    assert_equal(cursor, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
