"""Match a literal prefix or require complete input."""
from datastructures import ByteLiteral, parse_prefix, parse_all


def main() raises:
    var scheme = ByteLiteral("https:")
    print(parse_prefix(scheme, "https://example.net").offset)
    print(Bool(parse_all(scheme, "https://example.net")))
