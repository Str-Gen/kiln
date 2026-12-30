"""Exact affine examples in independent coordinate systems."""

from datastructures import DimensionSystem, DimensionBase, AffineUnit, ExactUnit


struct Temperature(DimensionBase):
    comptime symbol: StaticString = "K"


struct Length(DimensionBase):
    comptime symbol: StaticString = "m"


comptime S = DimensionSystem[Temperature, Length]
comptime K = S.Base[Temperature]
comptime M = S.Base[Length]
comptime Celsius = AffineUnit[K, 1, 1, 5463, 20]
comptime Fahrenheit = AffineUnit[K, 5, 9, 45967, 180]
comptime Kelvin = AffineUnit[K]
comptime Station = AffineUnit[M, 3, 2, -7, 3]
comptime Meter = ExactUnit[M]
