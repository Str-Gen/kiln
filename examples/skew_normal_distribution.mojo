"""Compare the tails of an asymmetric bell-shaped law."""
from datastructures import SkewNormalDistribution


def main() raises:
    var law = SkewNormalDistribution(0.5, 1.25, 4)
    print(law.pdf(0.75), law.cdf(0.75), law.survival(0.75))
    print(law.quantile(0.05), law.inverse_survival(1e-12))
    var ps: List[Float64] = [0.25, 0.5, 0.75]
    print(law.quantile_many[4](ps))
