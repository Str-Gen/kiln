"""An ellipse with semiaxes a and b has perimeter 4 a E(k)."""
from std.math import sqrt
from datastructures import ellint_2


def main() raises:
    var a = Float64(5)
    var b = Float64(3)
    var k = sqrt(1 - (b / a) ** 2)
    print(4 * a * ellint_2(k))
