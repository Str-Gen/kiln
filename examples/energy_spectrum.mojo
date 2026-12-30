"""Separate the constant and alternating components of a signal."""

from datastructures import energy_spectrum


def main() raises:
    var x: List[Float64] = [3, 1, 3, 1, 3, 1, 3, 1]
    var energy = energy_spectrum(x)
    print("DC energy", energy[0])
    print("Nyquist energy", energy[len(x) // 2])
