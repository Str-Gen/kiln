"""Order signed integer keys and reuse auxiliary storage."""

from datastructures import (
    SignedRadixScratch,
)


def main() raises:
    var scratch = SignedRadixScratch()
    scratch.reserve(32)
    var values: List[Int] = [3, Int.min, -2, 3, 7, Int.max]
    scratch.sort(Span(values))
    print(values)
    print(scratch.capacity())
