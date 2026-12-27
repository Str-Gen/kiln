"""Replace each question mark with its one-based byte position."""
from std.collections import Span
from datastructures import ByteLiteral, ByteRange, parse_transform


def main() raises:
    def position(hit: ByteRange) raises -> List[UInt8]:
        var digits = String(hit.start + 1)
        var result = List[UInt8]()
        result.extend(digits.as_bytes())
        return result^

    var output = parse_transform(ByteLiteral("?"), "? + ?", position)
    print(String(from_utf8=Span(output)))
