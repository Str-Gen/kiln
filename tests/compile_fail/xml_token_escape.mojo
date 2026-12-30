"""Borrowed attributes cannot survive replacement of the XML buffer."""
from datastructures import XMLLexer


def main() raises:
    var input = String("<x a='123'/>")
    var cursor = XMLLexer(input)
    _ = cursor.next()
    var token = cursor.next().value()
    input += " "
    print(token.raw)
