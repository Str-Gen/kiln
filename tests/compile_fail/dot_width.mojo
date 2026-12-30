"""A DOT lexical scan uses power-of-two groups through 64 only."""

from datastructures import DOTLexer


def main() raises:
    var cursor = DOTLexer('"text"')
    _ = cursor.next[3]()
