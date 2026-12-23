"""Chunks cannot be used after clearing the ring."""

from datastructures import CircularBuffer


def main() raises:
    var b = CircularBuffer[String](1)
    _ = b.append("old")
    var first, second = b.chunks()
    b.clear()
    print(first[0], len(second))
