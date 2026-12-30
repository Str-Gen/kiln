"""Convert footage without rounding through a binary fraction."""

from std.collections import ImmSpan
from datastructures import DimensionSystem, DimensionBase, ExactUnit, Rational


struct Length(DimensionBase):
    comptime symbol: StaticString = "m"


comptime L = DimensionSystem[Length].Base[Length]
comptime Foot = ExactUnit[L, 381, 1250]
comptime Inch = ExactUnit[L, 127, 5000]


def main() raises:
    var feet = Rational(7, 2)
    var inches = Foot().convert(feet, Inch())
    print(feet, "feet =", inches, "inches")
    debug_assert(inches == Rational(42))
    var parts: List[Int64] = [1, 2, 3, 4, 5]
    var out_counts = List[Int64](length=5, fill=0)
    Foot().convert_counts[4](ImmSpan(parts), Inch(), Span(out_counts))
    print(out_counts)
