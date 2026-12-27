"""Evaluate a shifted numerator fraction on the unit interval."""

from datastructures import NoncentralBetaDistribution


def main() raises:
    var law = NoncentralBetaDistribution(2, 4, 3)
    print(law.pdf(0.25), law.tails(0.25))
    print(law.quantile(0.025), law.inverse_survival(0.025))
    var ps: List[Float64] = [1e-12, 0.01, 0.05]
    print(law.quantile_many[4, True](ps))
