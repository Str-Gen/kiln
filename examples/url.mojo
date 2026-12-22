"""Percent-encode arbitrary bytes and distinguish literal plus from space."""

from datastructures import QueryPairs, percent_encode, percent_decode


def main() raises:
    var raw = String("one + two")
    var encoded = percent_encode(raw.as_bytes())
    print(String(from_utf8=Span(encoded)))  # one%20%2B%20two
    var back = percent_decode(encoded)
    print(String(from_utf8=Span(back)))  # one + two
    var query = String("tag=mojo&flag&empty=&tag=data%26code")
    for pair in QueryPairs(query.as_bytes()):
        var key = percent_decode(pair.key)
        var value = percent_decode(pair.value)
        print(
            String(from_utf8=Span(key)),
            pair.has_value,
            String(from_utf8=Span(value)),
        )
