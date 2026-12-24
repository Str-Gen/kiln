"""Decode escaped delimiters and quotes without imposing UTF-8 on the API."""
from datastructures import decode_escaped_list, decode_escaped_fields


def main() raises:
    var text = StringSpan('red,"left,right",a\\,b,\\"quoted\\",')
    for field in decode_escaped_list[16](text.as_bytes()):
        print(String(from_utf8=Span(field)))

    var together = decode_escaped_fields[16](text.as_bytes())
    print(len(together), String(from_utf8=together[1]))
