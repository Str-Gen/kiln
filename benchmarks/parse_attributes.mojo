"""Owned captures over prepared rules and unaligned input."""
from std.benchmark import keep
from datastructures import (
    AttributeParser,
    ByteBetween,
    ByteClass,
    ByteLiteral,
    ByteRange,
    attribute_optional,
    attribute_repeat,
    attribute_sequence,
    byte_capture,
    byte_repeat,
    parse_attribute,
)
from value_timing import header, measure


def _spans[P: AttributeParser](parser: P, doc: String) raises -> UInt64:
    comptime assert P.Attribute == List[ByteRange]
    var result = parse_attribute(parser, doc, 1)
    keep(result)
    if not result:
        return 137
    ref hits = rebind[List[ByteRange]](result.value.value())
    return UInt64(
        257 * len(hits) + 17 * result.result.offset + hits[len(hits) // 2].start
    )


def _runs[width: Int](n: Int, input: String) raises:
    var ranges = attribute_repeat[width](byte_capture(ByteBetween(48, 57)))
    var missing = attribute_repeat[width](
        byte_capture(ByteBetween(48, 57)), minimum=n + 1
    )
    var members = attribute_repeat[width](byte_capture(ByteClass("0123456789")))
    var run = byte_capture(byte_repeat[width](ByteBetween(48, 57)))

    def collect() raises {ranges, input} -> UInt64:
        return _spans(ranges, input)

    def rollback() raises {missing, input} -> UInt64:
        return _spans(missing, input)

    def by_class() raises {members, input} -> UInt64:
        return _spans(members, input)

    def whole() raises {run, input} -> UInt64:
        var r = parse_attribute(run, input, 1)
        keep(r)
        return UInt64(257 * len(r.value.value()) + r.result.offset)

    var reps = max(1, 4096 // n)
    for sample in range(-2, 7):
        measure(0, n, width, sample, collect, repetitions=reps)
        measure(1, n, width, sample, rollback, repetitions=reps)
        measure(2, n, width, sample, by_class, repetitions=reps)
        measure(3, n, width, sample, whole, repetitions=reps)


def _records(n: Int) raises:
    var grammar = attribute_repeat[1](
        attribute_sequence(
            attribute_optional(byte_capture(ByteClass("+-"))),
            byte_capture(ByteBetween(48, 57)),
            byte_capture(ByteLiteral(";")),
        )
    )
    var input = String("!")
    for i in range(n):
        if i % 2:
            input.write("-")
        input.write(i % 10, ";")

    def fields() raises {grammar, input} -> UInt64:
        var r = parse_attribute(grammar, input, 1)
        keep(r)
        ref all = r.value.value()
        ref middle = all[len(all) // 2]
        return UInt64(
            257 * len(all)
            + 17 * r.result.offset
            + middle[1].start
            + Int(Bool(middle[0]))
        )

    var reps = max(1, 4096 // n)
    for sample in range(-2, 7):
        measure(4, n, 1, sample, fields, repetitions=reps)


def main() raises:
    header()
    for n in [7, 65, 257, 4099, 65539]:
        var doc = String("!", String("7") * n, "?")
        comptime for width in [1, 8, 16, 32, 64]:
            _runs[width](n, doc)
        _records(n)
