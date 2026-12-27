from datastructures import IPv6Address


def main() raises:
    var address = IPv6Address.parse("2001:0DB8:0:0:0:0:0:21")
    print(address, address.octets())
