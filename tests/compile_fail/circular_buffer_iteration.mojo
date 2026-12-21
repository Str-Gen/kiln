"""A borrowed iterator cannot survive removal."""

from datastructures import CircularBuffer


def main() raises:
    var b = CircularBuffer[String](1)
    _ = b.append("old")
    for value in b:
        _ = b.popleft()
        print(value)
