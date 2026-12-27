"""Measure the squared length of a shifted normal vector."""

from datastructures import NoncentralChiSquaredDistribution


def main() raises:
    var law = NoncentralChiSquaredDistribution(4, 9)
    print(law.pdf(8), law.tails(8))
    print(law.quantile(0.025), law.inverse_survival(0.025))
    var ps: List[Float64] = [1e-12, 0.01, 0.05]
    print(law.quantile_many[4, True](ps))
