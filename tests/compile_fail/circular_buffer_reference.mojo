"""Eviction invalidates an element borrow."""

from datastructures import CircularBuffer


def main() raises:
    var b = CircularBuffer[String](1)
    _ = b.append("old")
    ref old = b[0]
    _ = b.append("new")
    print(old)
