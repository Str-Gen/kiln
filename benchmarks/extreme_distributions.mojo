"""Analytic queries for four radial and maximum distributions."""

from datastructures import (
    ParetoDistribution,
    RayleighDistribution,
    ExtremeValueDistribution,
    GeneralizedExtremeValueDistribution,
)
from extreme_inputs import extreme_inputs
from law_timing import measure_law
from gamma_timing import header


def main() raises:
    header()
    for n in [13, 67, 1027]:
        for m in range(4):
            for g in [0, 1, 3, 7]:
                var d = extreme_inputs(m, g, n)
                match m:
                    case 0:
                        measure_law(ParetoDistribution(d.a, d.b), d)
                    case 1:
                        measure_law(RayleighDistribution(d.a), d)
                    case 2:
                        measure_law(ExtremeValueDistribution(d.a, d.b), d)
                    case _:
                        measure_law(
                            GeneralizedExtremeValueDistribution(d.a, d.b, d.c),
                            d,
                        )
