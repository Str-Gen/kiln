from datastructures import BinomialSampler, MT19937


def main() raises:
    # How many packets from each batch reach their destination?
    var stream = MT19937(42)
    var arrivals = BinomialSampler(1200, 0.98)
    var counts = Array[Int, 5](fill=0)
    arrivals.sample_into(stream, Span(counts))
    print(counts)
