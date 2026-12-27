from datastructures import GeometricSampler, MT19937


def main() raises:
    var waits = GeometricSampler(0.125)
    var stream = MT19937(42)
    print("trials through first success", 1 + waits.sample(stream))
    print("failures at uniform input 0.9", waits.from_unit(0.9))
