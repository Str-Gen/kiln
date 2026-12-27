from std.collections import Array, Span
from datastructures import IPv4Address


def main() raises:
    var output = Array[UInt8, 15](fill=0)
    var n = IPv4Address(0xC0000201).format_to(Span(output))
    print(String(from_utf8=Span(output)[:n]))
