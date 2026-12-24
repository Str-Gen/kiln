"""Represent f(x) = x² on a shifted interval by three terms."""
from datastructures import ChebyshevSeries, chebyshev_t, chebyshev_u


def main() raises:
    # On [1,3], x = 2+t and x² = 4.5 + 4 T_1(t) + 0.5 T_2(t).
    var terms: List[Float64] = [9, 4, 0.5]
    var f = ChebyshevSeries(terms, 1, 3)
    var xs: List[Float64] = [1, 1.25, 2, 2.5, 3]
    print("squares", f.values[4](xs))
    print("slopes", f.derivative().values[4](xs))
    print("area", f.integral())
    print("basis at zero", chebyshev_t(2, 0), chebyshev_u(2, 0))
