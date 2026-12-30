"""Average speeds on equal-length legs."""

from datastructures import HarmonicMean


def main() raises:
    var h = HarmonicMean()
    h.add(60)
    h.add(40)
    print("Average speed", h.value())
