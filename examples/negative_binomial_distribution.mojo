from datastructures import NegativeBinomialDistribution


def main() raises:
    var failures = NegativeBinomialDistribution(5, 0.6)
    var counts: List[Int] = [0, 1, 2, 3, 4]
    print(failures.pmf_many[4](counts))
    print(failures.quantile(0.95))
