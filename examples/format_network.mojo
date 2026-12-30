from datastructures import IPv4Network, IPv6Network


def main() raises:
    print(IPv4Network.parse("192.0.2.192/24"))
    print(IPv6Network.parse("2001:0DB8:1::1/32"))
