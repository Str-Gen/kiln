from std.collections import Span
from datastructures import utf16_to_utf8, UnicodePolicy


def main() raises:
    var units: List[UInt16] = [0xD800, 65, 66]
    var bytes = List[UInt8](length=8, fill=0)
    var result = utf16_to_utf8(units, Span(bytes), 0, UnicodePolicy.nowide)
    print(result.next, result.written)
