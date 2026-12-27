from datastructures import HyperexponentialDistribution


def main() raises:
    var weights: List[Float64] = [1, 2, 5]
    var rates: List[Float64] = [0.125, 1, 4]
    var law = HyperexponentialDistribution(weights, rates)
    print(law.pdf(0.75), law.tails(0.75))
    print(law.quantile(0.025), law.inverse_survival(0.025))
    print(law.mean(), law.variance())
    var ps: List[Float64] = [1e-12, 0.01, 0.05]
    print(law.quantile_many[4, True](ps))
