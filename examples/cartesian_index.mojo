"""Map a selected grid position to its ordinal and back."""
from std.collections import ImmSpan
from datastructures import (
    cartesian_pairs,
    cartesian_index,
    cartesian_coordinates,
)


def main() raises:
    var labels = [String("a"), String("b")]
    var values = [1, 2, 3]
    var rows = cartesian_pairs(ImmSpan(labels), ImmSpan(values))
    var k = cartesian_index(rows, 1, 1)
    var pair = rows[k]
    print(k, pair.first(), pair.second())
    print(cartesian_coordinates(rows, k))
