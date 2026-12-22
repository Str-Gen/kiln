"""Byte transformations for ASCII protocol fields."""

from datastructures import ascii_lower, ascii_upper_inplace, join_bytes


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
