from std.collections import Span
from datastructures import utf32_to_utf8, UnicodePolicy


def main() raises:
    var points: List[UInt32] = [0x41, 0xD800, 0x1F34E]
    var bytes = List[UInt8](length=8, fill=0)
    var result = utf32_to_utf8(points, Span(bytes), 0, UnicodePolicy.nowide)
    print(result.written, bytes)
