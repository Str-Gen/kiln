"""A three-axis product retains the original cell types."""
from std.collections import ImmSpan
from datastructures import cartesian_triples, cartesian_index


def main() raises:
    var sizes = [String("S"), String("L")]
    var prices = [9, 12]
    var delivery = [False, True]
    var options = cartesian_triples(
        ImmSpan(sizes), ImmSpan(prices), ImmSpan(delivery)
    )
    var selected = options[cartesian_index(options, 1, 1, 0)]
    print(selected.first(), selected.second(), selected.third())
