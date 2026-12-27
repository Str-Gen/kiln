"""Evaluate complementary tails directly and keep the smaller probability."""

from datastructures import (
    NormalDistribution,
    BinomialDistribution,
    PoissonDistribution,
    EmpiricalCDF,
)


def main() raises:
    var standard = NormalDistribution()
    print(standard.cdf(0))  # 0.5
    print(standard.pdf(0), standard.inverse_survival(1e-20))
    print(standard.survival(9))  # Small and positive.
    var measured = NormalDistribution(mean=50, scale=5)
    print(measured.tails(55))  # Lower and upper probabilities at one sigma.
    var coins = BinomialDistribution(10, 0.5)
    print(coins.pmf(5), coins.survival(5))  # Exactly five, then at least six.
    var arrivals = PoissonDistribution(2.5)
    print(arrivals.pmf(2), arrivals.cdf(2))  # Exactly two, then at most two.
    var durations: List[Float64] = [5, 2, 1, 2, 9]
    var observed = EmpiricalCDF(Span(durations))
    print(observed.cdf(2), observed.quantile(0.6))  # 3/5 and 2.
    print(observed.at_rank(4))  # One-based, counting repeats.
