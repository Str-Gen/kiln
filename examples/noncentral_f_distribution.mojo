"""Query a variance ratio with noncentral numerator."""

from datastructures import NoncentralFDistribution


def main() raises:
    var law = NoncentralFDistribution(3, 10, 4.5)
    print(law.pdf(2.25), law.tails(2.25))
    print(law.quantile(0.025), law.inverse_survival(0.025))
    var ps: List[Float64] = [1e-12, 0.01, 0.05]
    print(law.quantile_many[4, True](ps))
