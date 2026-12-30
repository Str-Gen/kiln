"""A token must not survive mutation of the original String."""
from datastructures import INFOLexer


def main() raises:
    var source = String("a b")
    var cursor = INFOLexer(StringSpan(source))
    var token = cursor.next().value()
    source.write(" more")
    print(token.raw)
