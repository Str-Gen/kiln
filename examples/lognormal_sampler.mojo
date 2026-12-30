from datastructures import LognormalSampler, MT19937


def main() raises:
    var stream = MT19937(255)
    var law = LognormalSampler(-0.5, 0.75)
    print(law.from_standard(0))  # median
    print(law.sample(stream))
    var x, y = law.sample_pair(stream)
    print(x, y)
