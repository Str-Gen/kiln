"""Inspect byte offsets while a JSON record arrives in pieces."""

from datastructures import JSONToken, JSONValidator


def main() raises:
    var parser = JSONValidator(max_depth=8)

    def visit(token: JSONToken):
        print(token.kind, token.start, token.end)

    parser.feed(StringSpan('{"reading":-12.').as_bytes(), visit)
    parser.feed(StringSpan('5,"ok":true}').as_bytes(), visit)
    parser.finish(visit)
    print(parser.consumed())
