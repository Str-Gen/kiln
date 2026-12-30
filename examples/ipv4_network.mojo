from datastructures import IPv4Address, IPv4Network


def main() raises:
    var block = IPv4Network(IPv4Address.parse("192.0.2.35"), 27)
    print(block.network(), block.last_address())
    print(block.contains(IPv4Address.parse("192.0.2.64")))
