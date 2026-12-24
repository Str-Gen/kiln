"""Keep a bounded set of the earliest low readings from one stream."""
from datastructures import partial_sort_copy


def main() raises:
    var readings: List[Int] = [21, 13, 5, 21, 34, 8, 2, 13]
    var stream = iter(readings.copy())
    print(partial_sort_copy(stream, 4))
    print(partial_sort_copy[width=4](Span(readings), 4))
    print(partial_sort_copy(Span(readings), 3, lambda a, b: a > b))
