"""Declare a dimension system for a video timeline."""

from datastructures import DimensionBase, DimensionSystem, Dimension


struct Frame(DimensionBase):
    comptime symbol: StaticString = "frame"


struct Second(DimensionBase):
    comptime symbol: StaticString = "s"


comptime Video = DimensionSystem[Frame, Second]


def main():
    var duration = Video.Base[Second]()
    var rate = Dimension[Video, 1, -1]()
    print(duration, rate)
    debug_assert(rate.exponent[Second]() == -1)
