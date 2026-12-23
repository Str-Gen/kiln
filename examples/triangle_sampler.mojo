from datastructures import TriangleSampler, MT19937


def main() raises:
    var law = TriangleSampler(0, 0.5, 1)
    var rng = MT19937(1)
    for _ in range(4):
        print(law.sample(rng))
