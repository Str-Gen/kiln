"""A mutable third column does not grant writes to the second."""
from std.collections import ImmSpan, MutSpan
from datastructures import zip_three


def main() raises:
    var x = [1]
    var y = [2]
    var z = [3]
    var rows = zip_three(MutSpan(x), ImmSpan(y), MutSpan(z))
    var row = rows[0]
    row.second() = 4
