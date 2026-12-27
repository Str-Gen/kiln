from std.collections import Span
from datastructures import utf8_to_utf32, UnicodePolicy


def main() raises:
    var bytes: List[UInt8] = [65, 0, 0xF0, 0x9F, 0x8D, 0x8E, 255]
    var points = List[UInt32](length=4, fill=0)
    var result = utf8_to_utf32[4](bytes, Span(points), 0, UnicodePolicy.nowide)
    print(result.written, points)
