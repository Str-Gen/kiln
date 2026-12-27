"""Use a signed normal shift in a Student ratio."""

from datastructures import NoncentralTDistribution


def main() raises:
    var law = NoncentralTDistribution(7, -1.5)
    print(law.pdf(-1), law.tails(-1))
    print(law.quantile(0.025), law.inverse_survival(0.025))
    var ps: List[Float64] = [1e-12, 0.01, 0.05]
    print(law.quantile_many[4, True](ps))
