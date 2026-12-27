from std.collections import Array, Span
from datastructures import IPv4Address, IPv6Address


def main() raises:
    var address = IPv6Address.from_ipv4(IPv4Address.parse("192.0.2.1"))
    var output = Array[UInt8, 39](fill=0)
    var n = address.format_to(Span(output))
    print(String(from_utf8=Span(output)[:n]))
