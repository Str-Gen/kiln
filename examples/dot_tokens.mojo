"""Distinguish the DOT node keyword from a quoted node name."""

from datastructures import DOTLexer, DOTTokenKind


def main() raises:
    var cursor = DOTLexer('node [color=red]; "node" -> b;')
    while True:
        var tok = cursor.next[16]()
        if tok.kind == DOTTokenKind.end:
            break
        print(tok.start, tok.end, tok.kind, tok.value)
