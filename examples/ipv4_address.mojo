from datastructures import IPv4Address


def main() raises:
    var address = IPv4Address.parse("192.0.2.1")
    print(address, address.value, address.octets())
