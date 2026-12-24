"""Write an integer directly into the middle of a byte buffer."""
from datastructures import format_integer


def main() raises:
    var data = List[UInt8](length=24, fill=46)
    var n = format_integer[8, True](Int32(-32522), Span(data)[1:], 16)
    print(n)
    # SAFETY: only ASCII periods and integer text occur here.
    print(StringSpan(unsafe_from_utf8=Span(data)[: n + 2]))
