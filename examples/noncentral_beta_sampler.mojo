from datastructures import NoncentralBetaSampler, MT19937


def main() raises:
    var stream = MT19937(91)
    var split = NoncentralBetaSampler(2.5, 6, 12)
    var (signal, background) = split.sample_pair(stream)
    print("signal fraction", signal, "background fraction", background)
