"""Extract a list of name and value spans with committed delimiters."""
from datastructures import (
    ByteBetween,
    ByteLiteral,
    byte_repeat,
    byte_capture,
    attribute_sequence,
    attribute_repeat,
    parse_attribute,
)


def main() raises:
    var grammar = attribute_repeat(
        attribute_sequence(
            byte_capture(byte_repeat(ByteBetween(97, 122), minimum=1)),
            byte_capture(ByteLiteral("=")),
            byte_capture(byte_repeat(ByteBetween(48, 57), minimum=1)),
            byte_capture(ByteLiteral(";")),
        ),
        minimum=1,
    )
    var input = String("id=34;count=7;")
    var parsed = parse_attribute(grammar, input, entire=True)
    if parsed:
        for record in parsed.value.value():
            print(
                input[byte = record[0].start : record[0].stop],
                input[byte = record[2].start : record[2].stop],
            )
