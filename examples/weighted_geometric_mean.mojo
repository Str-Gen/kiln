"""Annualize growth with unequal durations."""

from datastructures import WeightedGeometricMean


def main() raises:
    var g = WeightedGeometricMean()
    g.add(1.05, 3)
    g.add(0.98, 2)
    print("Annual factor", g.value())
