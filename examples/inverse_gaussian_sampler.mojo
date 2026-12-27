from datastructures import InverseGaussianSampler, MT19937


def main() raises:
    var stream = MT19937(17)
    var passage = InverseGaussianSampler(3, 8)
    print("first passage", passage.sample(stream))
    print("given a normal and a uniform", passage.from_standard(-0.25, 0.5))
