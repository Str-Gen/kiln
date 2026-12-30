"""Convert a Fahrenheit reading to exact Celsius degrees."""

from datastructures import DimensionBase, DimensionSystem, AffineUnit, Rational


struct Temperature(DimensionBase):
    comptime symbol: StaticString = "K"


def main() raises:
    comptime D = DimensionSystem[Temperature].Base[Temperature]
    comptime Celsius = AffineUnit[D, 1, 1, 5463, 20]
    comptime Fahrenheit = AffineUnit[D, 5, 9, 45967, 180]
    print(Fahrenheit.Point(Rational(77)).to(Celsius()).value())
