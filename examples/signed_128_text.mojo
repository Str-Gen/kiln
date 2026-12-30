"""Print a signed 128-bit reading without a radix prefix."""

from datastructures import integer_string


def main() raises:
    var reading = -(Int128(1) << 96) - 255
    var label = integer_string[16, True](reading, 16)
    print(label)
    debug_assert(label == "-10000000000000000000000FF")
