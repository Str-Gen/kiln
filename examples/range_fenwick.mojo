"""Apply interval corrections and read the adjusted subtotals."""
from datastructures import RangeFenwick


def main() raises:
    var values: List[Int64] = [5, 3, 7, 0]
    var t = RangeFenwick(values)
    t.add(0, 3, -2)
    t.add(1, 4, 4)
    print(t.prefix_sum(3), t.range_sum(2, 4))
