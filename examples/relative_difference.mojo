from std.math import nextafter
from datastructures import (
    relative_difference,
    epsilon_difference,
    epsilon_difference_many,
)


def main() raises:
    var one = Float64(1)
    var neighbor = nextafter(one, Float64(2))
    print(relative_difference(one, neighbor))
    print(epsilon_difference(one, neighbor))
    var a: List[Float64] = [1, 0, -2]
    var b: List[Float64] = [neighbor, -0.0, -2.01]
    print(epsilon_difference_many[4](a, b))
