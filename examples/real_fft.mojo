"""Suppress alternating noise by removing the Nyquist component."""

from std.complex import ComplexFloat64 as C
from datastructures import RealFFTPlan


def main() raises:
    var readings: List[Float64] = [4, 2, 5, 1, 4, 2, 5, 1]
    var p = RealFFTPlan(len(readings))
    var spectrum = p.forward(readings)
    spectrum[p.bins() - 1] = C(0)
    print(p.inverse(spectrum))
