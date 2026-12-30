from std.collections import ImmSpan
from datastructures import IPv4Address, IPv4Network


def main() raises:
    var a = [IPv4Address(42)]
    print(IPv4Network(a[0], 0).count_matches[3](ImmSpan(a)))
