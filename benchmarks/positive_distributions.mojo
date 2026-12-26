"""Analytic queries for four positive continuous distributions."""

from datastructures import (
    ExponentialDistribution,
    GammaDistribution,
    WeibullDistribution,
    LognormalDistribution,
)
from positive_inputs import positive_inputs
from law_timing import measure_law
from gamma_timing import header


def main() raises:
    header()
    for n in [13, 67, 1027]:
        for m in range(4):
            for g in [0, 1, 3, 7]:
                var d = positive_inputs(m, g, n)
                match m:
                    case 0:
                        measure_law(ExponentialDistribution(d.a), d)
                    case 1:
                        measure_law(GammaDistribution(d.a, d.b), d)
                    case 2:
                        measure_law(WeibullDistribution(d.a, d.b), d)
                    case _:
                        measure_law(LognormalDistribution(d.a, d.b), d)
