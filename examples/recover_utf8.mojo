from std.collections import Span
from datastructures import utf8_to_utf16, UnicodePolicy


def main() raises:
    var bytes: List[UInt8] = [255, 0xF0, 0x9F, 0x8D, 0x8E]
    var units = List[UInt16](length=2, fill=0)
    var a = utf8_to_utf16(bytes, Span(units), 0, UnicodePolicy.nowide)
    print(a.next, a.written)
    var b = utf8_to_utf16(bytes, Span(units), a.next, UnicodePolicy.nowide)
    print(b.next, b.written)
