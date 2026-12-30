"""Write a signed decimal field into a fixed record and preserve a delimiter."""

from datastructures import format_integer


def main() raises:
    var record = Array[UInt8, 41](fill=44)
    var n = format_integer[8](Int128.min, Span(record)[:40])
    print(n, String(unsafe_from_utf8=Span(record)))
    debug_assert(n == 40 and record[40] == 44)
