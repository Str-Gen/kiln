"""Split on a comma followed by any number of spaces."""
from datastructures import ByteLiteral, byte_repeat, byte_then, parse_split


def main() raises:
    var separator = byte_then(ByteLiteral(","), byte_repeat(ByteLiteral(" ")))
    var text = "red, blue,, gold"
    for field in parse_split(separator, text):
        print(String(from_utf8=text.as_bytes()[field.start : field.stop]))
