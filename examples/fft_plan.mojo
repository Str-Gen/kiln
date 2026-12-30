"""Find a periodic component in repeated blocks of complex samples."""

from std.complex import ComplexFloat64 as C
from std.math import cos, sin, pi
from datastructures import FFTPlan


def main() raises:
    var plan = FFTPlan(15)
    for tone in [3, 7]:
        var x = List[C]()
        for j in range(len(plan)):
            var phase = 2 * Float64(pi) * Float64(tone * j) / Float64(len(plan))
            x.append(C(cos(phase), sin(phase)))
        plan.forward_inplace(x)
        var peak = 0
        for k in range(1, len(x)):
            if x[k].norm() > x[peak].norm():
                peak = k
        print("strongest bin", peak)
