"""Prefer the longer token by listing it first."""
from datastructures import ByteLiteral, byte_first, parse_prefix


def main() raises:
    var op = byte_first(ByteLiteral("<="), ByteLiteral("<"))
    print(parse_prefix(op, "<=42").offset)
