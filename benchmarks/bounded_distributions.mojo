"""Analytic queries for four bounded continuous distributions."""

from datastructures import (
    UniformDistribution,
    TriangularDistribution,
    ArcsineDistribution,
    BetaDistribution,
)
from bounded_inputs import bounded_inputs
from law_timing import measure_law
from gamma_timing import header


def main() raises:
    header()
    for n in [13, 67, 1027]:
        for m in range(4):
            for g in [0, 1, 3, 7]:
                var d = bounded_inputs(m, g, n)
                match m:
                    case 0:
                        measure_law(UniformDistribution(d.a, d.b), d)
                    case 1:
                        measure_law(TriangularDistribution(d.a, d.c, d.b), d)
                    case 2:
                        measure_law(ArcsineDistribution(d.a, d.b), d)
                    case _:
                        measure_law(BetaDistribution(d.a, d.b), d)
