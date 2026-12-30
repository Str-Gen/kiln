from datastructures import MT19937, NoncentralChiSquaredSampler


def main() raises:
    var engine = MT19937(7)
    # Three unit-variance sensors. One has a bias of two standard deviations.
    var energy = NoncentralChiSquaredSampler(3, 4)
    var block = Array[Float64, 5](fill=0)
    energy.sample_into(engine, Span(block))
    print("squared errors", block)
