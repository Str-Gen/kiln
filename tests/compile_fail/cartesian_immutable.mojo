"""A mutable outer factor cannot grant writes to the inner factor."""
from std.collections import ImmSpan, MutSpan
from datastructures import cartesian_pairs


def main() raises:
    var a = [1]
    var b = [2]
    var rows = cartesian_pairs(MutSpan(a), ImmSpan(b))
    rows[0].second() = 9
