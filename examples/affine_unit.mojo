"""A temperature reading and an interval have distinct static types."""

from datastructures import DimensionBase, DimensionSystem, AffineUnit, Rational


struct Temperature(DimensionBase):
    comptime symbol: StaticString = "K"


def main() raises:
    comptime System = DimensionSystem[Temperature]
    comptime Celsius = AffineUnit[System.Base[Temperature], 1, 1, 5463, 20]
    var room = Celsius().point(Rational(43, 2))
    var rise = Celsius.Delta(Rational(3))
    print("Room", room, "rise", rise)
