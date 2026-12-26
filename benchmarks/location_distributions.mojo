"""Analytic queries for four location-scale distributions."""

from datastructures import (
    LogisticDistribution,
    LaplaceDistribution,
    CauchyDistribution,
    SkewNormalDistribution,
)
from location_inputs import location_inputs
from law_timing import measure_law
from gamma_timing import header


def main() raises:
    header()
    for n in [13, 67, 1027]:
        for m in range(4):
            for g in [0, 1, 3, 7]:
                var d = location_inputs(m, g, n)
                match m:
                    case 0:
                        measure_law(LogisticDistribution(d.a, d.b), d)
                    case 1:
                        measure_law(LaplaceDistribution(d.a, d.b), d)
                    case 2:
                        measure_law(CauchyDistribution(d.a, d.b), d)
                    case _:
                        measure_law(SkewNormalDistribution(d.a, d.b, d.c), d)
