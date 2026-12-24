"""Pull only as many selected values as needed."""
from std.collections import ImmSpan
from datastructures import filtered, filter_lanes, LanePredicate


@fieldwise_init
struct Threshold(LanePredicate):
    comptime dtype = DType.int
    var low: Int

    def matches[width: Int](self, x: SIMD[.int, width]) -> SIMD[.bool, width]:
        return x.ge(self.low)


def main() raises:
    var items: List[Int] = [8, 3, 5, 6, 2, 9, 0]
    var cutoff = 5

    def select(x: Int) {cutoff} -> Bool:
        return x >= cutoff

    var it = filtered(items, select)
    print(next(it), next(it))
    var values = List[Int]()
    for x in filter_lanes[4](ImmSpan(items), Threshold(cutoff)):
        values.append(x)
    print(values)
