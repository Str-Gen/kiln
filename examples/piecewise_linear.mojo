"""Draw arrival times from a rate that varies linearly over the day."""

from datastructures import MT19937, PiecewiseLinearSampler


def main() raises:
    var hours: Array[Float64, 5] = [8, 10, 12, 14, 18]
    var rates: Array[Float64, 5] = [0, 3, 0, 0, 1]
    var arrivals = PiecewiseLinearSampler(Span(hours), Span(rates))
    print("Median hour", arrivals.from_unit(0.5))
    var engine = MT19937(1)
    for _ in range(4):
        print("Arrival hour", arrivals.sample(engine))
