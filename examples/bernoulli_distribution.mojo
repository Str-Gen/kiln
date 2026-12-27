from datastructures import BernoulliDistribution


def main() raises:
    var trial = BernoulliDistribution(0.25)
    print(trial.pmf(1), trial.cdf(0))
    print(trial.quantile(0.75), trial.quantile(0.9))
