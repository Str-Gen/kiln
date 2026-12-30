"""Project a digit run to its numeric value while recognizing a prefix."""
from std.collections import ImmSpan
from datastructures import (
    ByteBetween,
    ByteDecoder,
    ByteParserError,
    ByteRange,
    byte_capture,
    byte_repeat,
    parse_attribute_next,
)


@fieldwise_init
struct Decimal(ByteDecoder):
    comptime Value = Int

    def decode(
        self, data: ImmSpan[UInt8, _], hit: ByteRange
    ) raises ByteParserError -> Int:
        var value = 0
        for c in data[hit.start : hit.stop]:
            value = value * 10 + Int(c) - 48
        return value


def main() raises:
    var digits = byte_repeat(ByteBetween(48, 57), minimum=1, maximum=6)
    var number = byte_capture(digits^, Decimal())
    var cursor = 3
    var read = parse_attribute_next(cursor, number, "id=2048;")
    if read:
        print(read.value.value(), cursor)
