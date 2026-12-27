"""Invert a first-kind elliptic integral to recover sine and cosine."""
from datastructures import ellint_1, jacobi_elliptic


def main() raises:
    var k = Float64(0.875)
    var u = ellint_1(k, 0.4)
    var values = jacobi_elliptic(k, u)
    print(values.sn, values.cn, values.dn)
