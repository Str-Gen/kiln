from std.complex import ComplexFloat64
from datastructures import HermitianMatrix


def main() raises:
    var a = HermitianMatrix[False](2)
    a.set(0, 1, ComplexFloat64(2, 3))
    print(a[1, 0].re, a[1, 0].im)
