"""Evaluate the continued real zeta function with two sum policies."""
from datastructures import riemann_zeta, riemann_zeta_many, PlainSeries


def main() raises:
    print(riemann_zeta(2))
    var s: List[Float64] = [-5, -4, -1, 0, 0.5, 2, 3, 4, 8]
    print(riemann_zeta_many[4](s))
    print(riemann_zeta_many[4, PlainSeries](s))
