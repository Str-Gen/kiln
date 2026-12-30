from datastructures import hex_float_string
from std.math import nextafter


def main() raises:
    var value = Float64(0.1)
    print("stored decimal tenth", hex_float_string(value))
    print(
        "next binary64", hex_float_string[8, True](nextafter(value, Float64(1)))
    )
