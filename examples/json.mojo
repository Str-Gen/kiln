"""Inspect byte offsets while a JSON record arrives in pieces."""

from datastructures import (
    json_pointer,
    JSONSerializer,
    JSONDocument,
    JSONToken,
    JSONValidator,
)


def main() raises:
    var parser = JSONValidator(max_depth=8)

    def visit(token: JSONToken):
        print(token.kind, token.start, token.end)

    parser.feed(StringSpan('{"reading":-12.').as_bytes(), visit)
    parser.feed(StringSpan('5,"ok":true}').as_bytes(), visit)
    parser.finish(visit)
    print(parser.consumed())
    var source = String('{"reading":-12.5,"ok":true}')
    var doc = JSONDocument(source.as_bytes())
    print(doc.number(doc.member(0, "reading")))  # -12.5
    var sink = JSONSerializer(doc)
    var buffer = List[UInt8](length=5, fill=0)
    var output = List[UInt8]()
    while not sink.done():
        var size = sink.write(buffer)
        output.extend(Span(buffer)[:size])
    print(String(from_utf8=Span(output)))
    print(doc.kind(json_pointer(doc, "/ok")))  # true_value
