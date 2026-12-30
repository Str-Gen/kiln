from datastructures import hex_float_string
from std.math import nextafter


def main() raises:
    var one = Float32(1)
    print("one", hex_float_string(one))
    print("next binary32", hex_float_string(nextafter(one, Float32(2))))
