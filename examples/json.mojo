"""Inspect byte offsets while a JSON record arrives in pieces."""

from datastructures import JSONDocument, JSONToken, JSONValidator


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
