"""Borrow tag names while owning only the decoded attribute value."""
from datastructures import XMLLexer, XMLTokenKind


def main() raises:
    var input = String("<route from='A &amp; B'>north</route>")
    var lexer = XMLLexer(input)
    while True:
        var tok = lexer.next[16]()
        if not tok:
            break
        ref item = tok.value()
        if item.kind == XMLTokenKind.attribute:
            print(item.name, item.decoded())
        elif item.kind == XMLTokenKind.text:
            print(item.decoded())
