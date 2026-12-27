"""Replace runs of horizontal whitespace with a single space."""
from std.collections import Span
from datastructures import ByteClass, byte_repeat, parse_replace


def main() raises:
    var blanks = byte_repeat(ByteClass(" \t"), minimum=1)
    var out_bytes = parse_replace(blanks, "one   two\tthree", " ")
    print(String(from_utf8=Span(out_bytes)))
