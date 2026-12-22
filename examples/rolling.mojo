"""Observe each trailing window, including its initial short prefixes."""

from datastructures import (
    SlidingExtrema,
)


def main() raises:
    var extrema = SlidingExtrema[Int](3)
    for x in [5, 2, 2, 8, 7]:
        var pair = extrema.push(x)
        print(pair.low.value, pair.low.index, pair.high.value, pair.high.index)
