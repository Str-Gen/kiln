"""Express the difference between two readings in the first sensor's tick."""

from datastructures import DimensionSystem, DimensionBase, AffineUnit, Rational


struct Temperature(DimensionBase):
    comptime symbol: StaticString = "K"


def main() raises:
    comptime D = DimensionSystem[Temperature].Base[Temperature]
    comptime C = AffineUnit[D, 1, 1, 5463, 20]
    comptime F = AffineUnit[D, 5, 9, 45967, 180]
    var change: C.Delta = C.Point(Rational(23)) - F.Point(Rational(68))
    print(change)
