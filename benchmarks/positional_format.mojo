"""Render UTF-8 fields, format integers and join caller-owned values."""
from std.benchmark import keep
from std.sys import simd_width_of
from std.testing import assert_equal
from datastructures import (
    PositionalFormat,
    integer_field,
    quote_field,
    unquote_field,
    write_join,
)
from value_timing import header, measure


def _run(n: Int) raises:
    var repeated = String("a") * n
    var pattern = String("%2%:%1%/%%/") * n
    var plan = PositionalFormat(pattern)
    var data = List[Int](capacity=n)
    for i in range(n):
        data.append(i - 7)
    var special = String('λ:a\\b"') * n
    var quoted = quote_field(special)
    assert_equal(unquote_field(quoted), special)
    assert_equal(plan.argument_count(), 2)

    def format_values() raises {plan} -> UInt64:
        var value = plan.format(123, "row")
        keep(value)
        return UInt64(len(value.as_bytes()))

    def numeric() raises {data} -> UInt64:
        var size = UInt64(0)
        for x in data:
            var value = integer_field(x, width=8, zero_pad=True, show_plus=True)
            keep(value)
            size += UInt64(len(value.as_bytes()))
        return size

    def decode() raises {quoted} -> UInt64:
        var value = unquote_field(quoted)
        keep(value)
        return UInt64(len(value.as_bytes()))

    def join_values() raises {data} -> UInt64:
        var result = String()
        write_join(result, data, ", ")
        keep(result)
        return UInt64(len(result.as_bytes()))

    for j in range(-2, 7):
        measure(0, n, 1, j, format_values)
        measure(1, n, 1, j, numeric)
        comptime for w in [1, min(64, simd_width_of[UInt8]())]:

            def plain() raises {repeated} -> UInt64:
                var value = quote_field[w](repeated)
                keep(value)
                return UInt64(len(value.as_bytes()))

            def escape() raises {special} -> UInt64:
                var value = quote_field[w](special)
                keep(value)
                return UInt64(len(value.as_bytes()))

            measure(2, n, w, j, plain)
            measure(3, n, w, j, escape)
        measure(4, n, 1, j, decode)
        measure(5, n, 1, j, join_values)


def main() raises:
    header()
    for n in [7, 65, 257, 1027]:
        _run(n)
