from datastructures import IPv6Address, IPv6Network


def main() raises:
    var region = IPv6Network(IPv6Address.parse("2001:db8:40::1"), 48)
    var part = IPv6Network(IPv6Address.parse("2001:db8:40:f::a"), 64)
    print(part.network(), part.is_subnet_of(region))
