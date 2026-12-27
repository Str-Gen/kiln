from datastructures import ChiSquaredSampler, MT19937


def main() raises:
    var stream = MT19937(73)
    var energy = ChiSquaredSampler(3)
    print("sum of three squared standardized errors", energy.sample(stream))
