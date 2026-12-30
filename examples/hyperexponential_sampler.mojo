from datastructures import HyperexponentialSampler, MT19937


def main() raises:
    var stream = MT19937(256)
    var weights: List[Float64] = [1, 0, 3]
    var rates: List[Float64] = [0.5, 1, 3]
    var s = HyperexponentialSampler(weights, rates)
    print(s.phase(0.25))  # the tie skips the zero weight
    var index, wait = s.sample_with_phase(stream)
    print(index, wait)
