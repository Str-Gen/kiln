"""Reuse an oscillatory quadrature plan across several frequencies."""

from std.math import exp
from datastructures import OouraCosine, OouraSine


def decay(x: Float64) -> Float64:
    return exp(-x)


def main() raises:
    var sine = OouraSine()
    var cosine = OouraCosine()
    for w in [Float64(-2), Float64(1), Float64(4)]:
        var a = sine.integrate(decay, w)
        var b = cosine.integrate(decay, w)
        print(w, a.status, a.value, b.status, b.value)
