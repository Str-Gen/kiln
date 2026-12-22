"""Observe each trailing window, including its initial short prefixes."""

from datastructures import (
    SlidingDistinct,
    SlidingMedian,
    SlidingExtrema,
)


def main() raises:
    var extrema = SlidingExtrema[Int](3)
    for x in [5, 2, 2, 8, 7]:
        var pair = extrema.push(x)
        print(pair.low.value, pair.low.index, pair.high.value, pair.high.index)

    var median = SlidingMedian[Int](4)
    for x in [9, 1, 1, 3, 7]:
        var pair = median.push(x)
        print(pair.lower, pair.upper)

    var unique = SlidingDistinct[String](2)
    print(unique.push("tea"), unique.push("coffee"), unique.push("coffee"))
