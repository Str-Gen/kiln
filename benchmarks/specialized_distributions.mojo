"""Densities, tails and both quantiles for four specialized laws."""
from datastructures import (
    InverseGammaDistribution,
    InverseGaussianDistribution,
    HyperexponentialDistribution,
    VonMisesDistribution,
)
from specialized_inputs import specialized_inputs
from law_timing import measure_law
from gamma_timing import header


def main() raises:
    header()
    for n in [13, 67, 1027]:
        for m in range(4):
            for g in [0, 1, 3, 7]:
                var d = specialized_inputs(m, g, n)
                match m:
                    case 0:
                        measure_law(InverseGammaDistribution(d.a, d.b), d)
                    case 1:
                        measure_law(InverseGaussianDistribution(d.a, d.b), d)
                    case 2:
                        var weights: List[Float64] = [1, 2, 5]
                        var rates: List[Float64] = [d.a, d.b, d.c]
                        measure_law(
                            HyperexponentialDistribution(weights, rates), d
                        )
                    case _:
                        measure_law(VonMisesDistribution(d.a, d.b), d)
