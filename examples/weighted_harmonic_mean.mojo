"""Average speeds weighted by distance."""

from datastructures import WeightedHarmonicMean


def main() raises:
    var speed = WeightedHarmonicMean()
    speed.add(60, 120)
    speed.add(40, 40)
    print("Distance over total time", speed.value())
