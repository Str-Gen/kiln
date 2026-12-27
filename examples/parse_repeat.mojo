"""Match two to four digits after a sign."""
from datastructures import (
    ByteBetween,
    ByteClass,
    byte_repeat,
    byte_then,
    parse_all,
)


def main() raises:
    var digits = byte_repeat(ByteBetween(48, 57), minimum=2, maximum=4)
    var signed = byte_then(ByteClass("+-"), digits^)
    print(Bool(parse_all(signed, "+108")))
