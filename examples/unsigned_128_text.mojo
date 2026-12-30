"""Format a two-word counter without narrowing the high half."""

from datastructures import integer_string


def main() raises:
    var count = (UInt128(1) << 127) + 42
    print(integer_string(count))
    var text = integer_string[16, True](count, 16)
    print(text)
    debug_assert(text == "8000000000000000000000000000002A")
