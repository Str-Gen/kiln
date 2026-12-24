"""Sample a normalized cardinal sine, including alternating zero slopes."""

from std.math import pi
from datastructures import sinc, sinc_many, sinc_derivative_many, sinc_radians


def main() raises:
    var x: List[Float64] = [-1, -0.5, 0, 0.5, 1, 1.5, 2]
    print(sinc_many[4](x))
    print(sinc_derivative_many[4](x))
    print(sinc(0.5), sinc_radians(Float64(pi) / 2))
