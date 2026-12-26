"""Analytic queries for four classical inference distributions."""

from datastructures import (
    ChiSquaredDistribution,
    StudentsTDistribution,
    FisherFDistribution,
    InverseChiSquaredDistribution,
)
from classical_inputs import classical_inputs
from law_timing import measure_law
from gamma_timing import header


def main() raises:
    header()
    for n in [13, 67, 1027]:
        for m in range(4):
            for g in [0, 1, 3, 7]:
                var d = classical_inputs(m, g, n)
                match m:
                    case 0:
                        measure_law(ChiSquaredDistribution(d.a), d)
                    case 1:
                        measure_law(StudentsTDistribution(d.a), d)
                    case 2:
                        measure_law(FisherFDistribution(d.a, d.b), d)
                    case _:
                        measure_law(InverseChiSquaredDistribution(d.a, d.c), d)
