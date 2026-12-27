from datastructures import GammaSampler, MT19937


def main() raises:
    var stream = MT19937(71)
    # Time until three arrivals with mean wait two seconds.
    var waits = GammaSampler(3, 2)
    var times = Array[Float64, 5](fill=0)
    waits.sample_into(stream, Span(times))
    print(times)
