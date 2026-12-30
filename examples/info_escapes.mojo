"""Convert INFO string fragments without parsing a whole document."""
from datastructures import escape_info, unescape_info, INFOLexer


def main() raises:
    var payload = String('host "A"\nC:\\logs')
    var escaped = escape_info[16](payload)
    print(escaped)
    print(unescape_info[16](escaped) == payload)
    var quoted = String('"', escaped, '"')
    var cursor = INFOLexer(StringSpan(quoted))
    print(cursor.next().value().decoded() == payload)
