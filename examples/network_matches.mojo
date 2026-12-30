from std.collections import ImmSpan, MutSpan
from datastructures import IPv4Address, IPv4Network


def main() raises:
    var prefix = IPv4Network.parse("192.0.2.0/24")
    var data = [
        prefix.network(),
        IPv4Address(0),
        prefix.last_address(),
        IPv4Address(1),
        prefix.network(),
    ]
    var flags = List[UInt8](length=len(data), fill=0)
    print(prefix.count_matches[4](ImmSpan(data)))
    _ = prefix.matches_into[4](ImmSpan(data), MutSpan(flags))
    print(flags)
