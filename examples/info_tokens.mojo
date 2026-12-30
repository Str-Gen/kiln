"""Inspect raw key and value spans before interpreting escape sequences."""
from datastructures import INFOLexer, INFOTokenKind


def main() raises:
    var input = String('host { name "eu;west" ; the semicolon is data\n}\n')
    var cursor = INFOLexer(StringSpan(input))
    while True:
        var item = cursor.next[16]()
        if not item:
            break
        ref token = item.value()
        if token.kind == INFOTokenKind.quoted:
            print(token.line, token.start, token.raw)
