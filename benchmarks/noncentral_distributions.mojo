"""Analytic queries for four noncentral distributions."""

from datastructures import (
    NoncentralBetaDistribution,
    NoncentralChiSquaredDistribution,
    NoncentralFDistribution,
    NoncentralTDistribution,
)
from noncentral_inputs import noncentral_inputs
from law_timing import measure_law
from gamma_timing import header


def main() raises:
    header()
    for n in [13, 67, 1027]:
        for m in range(4):
            for g in [0, 1, 3, 7]:
                var d = noncentral_inputs(m, g, n)
                match m:
                    case 0:
                        measure_law(
                            NoncentralBetaDistribution(d.a, d.b, d.c), d
                        )
                    case 1:
                        measure_law(
                            NoncentralChiSquaredDistribution(d.a, d.c), d
                        )
                    case 2:
                        measure_law(NoncentralFDistribution(d.a, d.b, d.c), d)
                    case _:
                        measure_law(
                            NoncentralTDistribution(d.a, d.c),
                            d,
                        )
