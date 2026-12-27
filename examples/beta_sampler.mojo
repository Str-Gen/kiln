from datastructures import BetaSampler, MT19937


def main() raises:
    var stream = MT19937(13)
    # Randomly split a budget without losing the smaller share.
    var split = BetaSampler(2, 7)
    var (left, right) = split.sample_pair(stream)
    print("first", left, "second", right)
