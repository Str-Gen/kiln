"""Percent-encode arbitrary bytes and distinguish literal plus from space."""

from datastructures import (
    URIView,
    PathSegments,
    QueryPairs,
    percent_encode,
    percent_decode,
)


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
    var path = String("/v1/a%2Fb//")
    for segment in PathSegments(path.as_bytes()):
        print(segment.start, segment.end, String(from_utf8=segment.encoded))
    var source = String("https://[::1]:8443/doc?flag&mode=read#")
    var uri = URIView(source.as_bytes())
    print(
        String(from_utf8=uri.host.encoded),
        uri.port.start,
        uri.fragment.present(),
    )
    print(
        len(PathSegments(uri.path.encoded)), len(QueryPairs(uri.query.encoded))
    )
