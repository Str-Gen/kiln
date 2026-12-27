from datastructures import PoissonSampler, MT19937


def main() raises:
    var arrivals = PoissonSampler(4.5)
    var stream = MT19937(42)
    for hour in range(3):
        print("hour", hour, "visits", arrivals.sample(stream))
