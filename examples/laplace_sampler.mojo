from datastructures import LaplaceSampler, MT19937


def main() raises:
    var engine = MT19937(253)
    var noise = LaplaceSampler(0, 0.25)
    var samples = Array[Float64, 5](fill=0)
    noise.sample_into(engine, Span(samples))
    print(samples)
    print(noise.from_unit(0.75))
