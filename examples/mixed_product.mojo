"""Differentiate a rational expression with two independent inputs."""

from datastructures import MixedJet


def main() raises:
    comptime J = MixedJet[2]
    var x = J.variable(3, 0)
    var y = J.variable(2, 1)
    var z = x * x / y
    print(z.value(), z.first(0), z.second(0, 1), z.second(1, 1))
