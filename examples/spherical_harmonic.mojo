"""Observe the phase of a complex spherical harmonic along the equator."""
from std.math import pi
from datastructures import spherical_harmonic, spherical_harmonic_many


def main() raises:
    var half_pi = Float64(pi) / 2
    var phi: List[Float64] = [0, half_pi, 2 * half_pi, 3 * half_pi]
    var theta = List[Float64](length=len(phi), fill=half_pi)
    var y = spherical_harmonic_many[4](1, 1, theta, phi)
    for i in range(len(y)):
        print(i, y[i].re, y[i].im)
    var south = spherical_harmonic(1, 0, Float64(pi), 0)
    print("south pole", south.re, south.im)
