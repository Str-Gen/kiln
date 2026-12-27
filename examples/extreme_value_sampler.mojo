from datastructures import ExtremeValueSampler, MT19937


def main() raises:
    var stream = MT19937(19)
    var peaks = ExtremeValueSampler(90, 5)
    print("one maximum", peaks.sample(stream))
    print("upper percentile", peaks.from_unit(0.99))
