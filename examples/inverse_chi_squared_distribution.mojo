"""Evaluate a scaled reciprocal chi-squared law."""

from datastructures import InverseChiSquaredDistribution


def main() raises:
    var law = InverseChiSquaredDistribution(8, 1.25)
    print(law.pdf(1.25), law.tails(1.25))
    print(law.quantile(0.025), law.inverse_survival(0.025))
    var ps: List[Float64] = [1e-12, 0.01, 0.05]
    print(law.quantile_many[4, True](ps))
