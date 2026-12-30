"""A decoder cannot retag a borrowed input with a longer-lived origin."""
from std.collections import ImmSpan
from datastructures import (
    ByteDecoder,
    ByteLiteral,
    ByteParserError,
    ByteRange,
    byte_capture,
    parse_attribute,
)


@fieldwise_init
struct Leak[o: ImmOrigin](ByteDecoder):
    comptime Value = ImmSpan[UInt8, Self.o]
    var owner: Self.Value

    def decode(
        self, data: ImmSpan[UInt8, _], hit: ByteRange
    ) raises ByteParserError -> Self.Value:
        return data[hit.start : hit.stop]


def main() raises:
    var parser = byte_capture(ByteLiteral("a"), Leak(StringSpan("").as_bytes()))
    var s = String("a")
    var res = parse_attribute(parser, s)
    print(len(res.value.value()))
