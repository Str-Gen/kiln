"""Remove the mean of a complex signal by dropping its DC coefficient."""

from std.complex import ComplexFloat64 as C
from datastructures import FFTPlan


def main() raises:
    var x: List[C] = [C(5), C(7), C(3), C(9)]
    var transform = FFTPlan(len(x))
    transform.forward_inplace(x)
    x[0] = C(0)
    transform.inverse_inplace(x)
    for z in x:
        print(z.re)
