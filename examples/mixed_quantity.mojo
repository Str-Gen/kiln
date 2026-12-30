"""A mixed length has an exact common tick and a derived speed."""

from datastructures import (
    DimensionBase,
    DimensionSystem,
    Dimension,
    ExactUnit,
    Rational,
)


struct Length(DimensionBase):
    comptime symbol: StaticString = "m"


struct Time(DimensionBase):
    comptime symbol: StaticString = "s"


comptime S = DimensionSystem[Length, Time]
comptime Foot = ExactUnit[S.Base[Length], 381, 1250]
comptime Inch = ExactUnit[S.Base[Length], 127, 5000]
comptime Second = ExactUnit[S.Base[Time]]
comptime Speed = ExactUnit[Dimension[S, 1, -1]]


def main() raises:
    var distance = Foot.Quantity(Rational(2)) + Inch.Quantity(Rational(3))
    var rate = distance / Second.Quantity(Rational(3))
    print(distance.value(), "inches")
    print(rate.to(Speed()))
