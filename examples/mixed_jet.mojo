"""Track linear combinations and a custom mixed second derivative."""

from datastructures import MixedJet


def main() raises:
    comptime J = MixedJet[2]
    var x = J.variable(3, 0)
    var y = J.variable(4, 1)
    var gradient: J.Gradient = [4, 3]
    var curvature: J.Curvature = [0, 1, 0]
    var z = J.seeded(12, gradient, curvature) + x - y
    print(z.value(), z.first(0), z.first(1), z.second(0, 1))
