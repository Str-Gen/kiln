"""Move a coordinate in survey ticks by an exact distance in meters."""

from datastructures import (
    DimensionSystem,
    DimensionBase,
    ExactUnit,
    AffineUnit,
    Rational,
)


struct Length(DimensionBase):
    comptime symbol: StaticString = "m"


def main() raises:
    comptime D = DimensionSystem[Length].Base[Length]
    comptime Station = AffineUnit[D, 3, 2, -7, 3]
    var point = Station.Point(Rational(6))
    var shift = ExactUnit[D].Quantity(Rational(3))
    print("New station reading", (point + shift).value())
