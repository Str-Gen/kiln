"""Percent-encode arbitrary bytes and distinguish literal plus from space."""

from datastructures import percent_encode, percent_decode


def main() raises:
    var raw = String("one + two")
    var encoded = percent_encode(raw.as_bytes())
    print(String(from_utf8=Span(encoded)))  # one%20%2B%20two
    var back = percent_decode(encoded)
    print(String(from_utf8=Span(back)))  # one + two
