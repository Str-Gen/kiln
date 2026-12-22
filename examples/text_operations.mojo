"""Byte transformations for ASCII protocol fields."""

from datastructures import (
    ascii_starts_with_ignore_case,
    ascii_ends_with_ignore_case,
    KMPMatcher,
    ascii_lower,
    ascii_upper_inplace,
    join_bytes,
)


def main() raises:
    var name = String("Content-TYPE")
    var key = ascii_lower(name.as_bytes())
    print(String(from_utf8=Span(key)))  # content-type
    ascii_upper_inplace(key)
    print(String(from_utf8=Span(key)))  # CONTENT-TYPE
    print(name)  # Content-TYPE

    var fields = List[List[UInt8]]()
    fields.append(key^)
    fields.append([52, 50])
    var record = join_bytes(fields, StringSpan("=").as_bytes())
    print(String(from_utf8=Span(record)))  # CONTENT-TYPE=42
    var matcher = KMPMatcher[UInt8](StringSpan("aba").as_bytes())
    print(matcher.feed(StringSpan("ab").as_bytes()))  # []
    print(matcher.feed(StringSpan("aba").as_bytes()))  # [0, 2]
    print(
        ascii_starts_with_ignore_case(
            name.as_bytes(), StringSpan("content").as_bytes()
        )
    )  # True
    print(
        ascii_ends_with_ignore_case(
            name.as_bytes(), StringSpan("type").as_bytes()
        )
    )  # True
