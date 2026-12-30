from datastructures import IPv6Address, IPv6Network, IPv4Address


def main() raises:
    var a = IPv6Network(IPv6Address.parse("::"), 0)
    print(a.contains(IPv4Address(0)))
