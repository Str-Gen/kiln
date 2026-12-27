from datastructures import FisherFSampler, MT19937


def main() raises:
    var stream = MT19937(190)
    var ratio = FisherFSampler(10, 20)
    # Compare the same observation on two scales.
    var other = stream.copy()
    print("variance ratio", ratio.sample(stream))
    print("log ratio", ratio.sample_log(other))
