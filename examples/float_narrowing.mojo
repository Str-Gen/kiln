from std.math import nextafter
from datastructures import checked_float_cast


def main() raises:
    var tie = Float64(1.00048828125)
    var neighbor = nextafter(tie, 2)
    print(checked_float_cast[.float16](tie))
    print(checked_float_cast[.float16](neighbor))
    print(checked_float_cast[.float32](Float64(-0.0)))
