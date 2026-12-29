"""Fill a third column from two read-only columns."""
from std.collections import ImmSpan, MutSpan
from datastructures import zip_three, ZipPolicy


def main() raises:
    var quantities: List[Int] = [2, 3, 7]
    var prices: List[Int] = [10, 4, 8]
    var totals: List[Int] = [0, 0, 0]
    var table = zip_three(
        ImmSpan(quantities),
        ImmSpan(prices),
        MutSpan(totals),
        policy=ZipPolicy.equal,
    )
    for row in table:
        row.third() = row.first() * row.second()
    print(totals)
