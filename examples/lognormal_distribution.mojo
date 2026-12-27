"""Evaluate a lognormal law and invert a probability in the upper tail."""
from datastructures import LognormalDistribution


def main() raises:
    var law = LognormalDistribution(0.25, 0.75)
    var x = Float64(4.0)
    print(law.pdf(x), law.cdf(x), law.survival(x))
    print(law.quantile(0.5), law.inverse_survival(1e-20))
    var xs: List[Float64] = [0.0, 1.0, x]
    for pair in law.tails_many[4](xs):
        print(pair[0], pair[1])
