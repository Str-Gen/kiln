"""A saved pair still borrows both owners."""
from std.collections import ImmSpan
from datastructures import cartesian_pairs


def main() raises:
    var a: List[Int] = [1]
    var b: List[Int] = [2]
    var rows = cartesian_pairs(ImmSpan(a), ImmSpan(b))
    var pair = rows[0]
    a.append(3)
    print(pair.first())
