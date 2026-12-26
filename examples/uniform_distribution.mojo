"""Convert ticks along a time interval into probabilities."""
from datastructures import UniformDistribution


def main() raises:
    var duration = UniformDistribution(3, 10)
    print(duration.pdf(7), duration.cdf(7), duration.survival(7))
    var ps: List[Float64] = [0, 0.1, 0.5, 0.9, 1]
    print(duration.quantile_many[4](ps))
