from datastructures import NegativeBinomialSampler, MT19937


def main() raises:
    var stream = MT19937(42)
    # Number of failed trials before collecting 50 successes.
    var misses = NegativeBinomialSampler(50, 0.25)
    for _ in range(5):
        print(misses.sample(stream))
