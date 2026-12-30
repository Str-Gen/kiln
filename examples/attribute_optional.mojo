"""A missing sign keeps the input available to the following digit."""
from datastructures import (
    ByteClass,
    ByteBetween,
    byte_capture,
    attribute_sequence,
    attribute_optional,
    parse_attribute,
)


def main() raises:
    var grammar = attribute_sequence(
        attribute_optional(byte_capture(ByteClass("+-"))),
        byte_capture(ByteBetween(48, 57)),
    )
    var samples: List[String] = ["+7", "8", "-3"]
    for input in samples:
        var result = parse_attribute(grammar, input, entire=True)
        if result:
            var (sign, digit) = result.value.take()
            print(input, Bool(sign), digit)
