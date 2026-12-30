"""Read a hexadecimal counter and leave the next field untouched."""

from datastructures import parse_integer


def main() raises:
    var token = String("10000000000000001,west")
    var (value, n) = parse_integer[.uint128, 16](token.as_bytes(), 16)
    print(value, n)
    debug_assert(value == (UInt128(1) << 64) + 1 and n == 17)
