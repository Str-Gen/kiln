"""Produce a heterogeneous tuple from three checks in input order."""
from std.collections import ImmSpan
from datastructures import (
    ByteBetween,
    ByteLiteral,
    ByteDecoder,
    ByteParserError,
    ByteRange,
    byte_capture,
    attribute_sequence,
    parse_attribute,
)


@fieldwise_init
struct Digit(ByteDecoder):
    comptime Value = Int

    def decode(
        self, data: ImmSpan[UInt8, _], hit: ByteRange
    ) raises ByteParserError -> Int:
        return Int(data[hit.start]) - 48


def main() raises:
    var parser = attribute_sequence(
        byte_capture(ByteBetween(65, 90)),
        byte_capture(ByteLiteral("=")),
        byte_capture(ByteBetween(48, 57), Digit()),
    )
    var result = parse_attribute(parser, "K=7", entire=True)
    if result:
        var (key, separator, number) = result.value.take()
        print(key, separator, number)
