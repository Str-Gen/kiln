from datastructures import VonMisesDistribution


def main() raises:
    var law = VonMisesDistribution(0.25, 6)
    print(law.pdf(0.75), law.tails(0.75))
    print(law.quantile(0.025), law.inverse_survival(0.025))
    print(law.mean(), law.variance())
    var ps: List[Float64] = [1e-12, 0.01, 0.05]
    print(law.quantile_many[4, True](ps))
