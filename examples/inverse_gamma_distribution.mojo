from datastructures import InverseGammaDistribution


def main() raises:
    var law = InverseGammaDistribution(3.5, 2)
    print(law.pdf(0.75), law.tails(0.75))
    print(law.quantile(0.025), law.inverse_survival(0.025))
    print(law.log_cdf(0.001), law.mean(), law.variance())
    var ps: List[Float64] = [1e-12, 0.01, 0.05]
    print(law.quantile_many[4, True](ps))
