"""Express a frame rate and duration with compile-time dimensions."""

from datastructures import Dimension, DimensionBase, DimensionSystem


struct Frame(DimensionBase):
    comptime symbol: StaticString = "frame"


struct Second(DimensionBase):
    comptime symbol: StaticString = "s"


comptime Video = DimensionSystem[Frame, Second]


def main():
    var duration = Video.Base[Second]()
    var frames = Video.Base[Frame]()
    var rate: Dimension[Video, 1, -1] = frames / duration
    var recovered: Video.Base[Frame] = rate * duration
    print(rate, recovered, rate.power[-1]())
