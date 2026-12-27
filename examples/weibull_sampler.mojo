from datastructures import WeibullSampler, MT19937


def main() raises:
    var stream = MT19937(71)
    var lifetimes = WeibullSampler(1.5, 500)
    var samples = Array[Float64, 5](fill=0)
    lifetimes.sample_into(stream, Span(samples))
    print("lifetimes", samples)
    print("median", lifetimes.from_unit(0.5))
