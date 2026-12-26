"""Checked byte fields, lazy recovery, column conversion and scientific output."""

from std.benchmark import keep, black_box
from std.collections import ImmSpan
from std.memory import bitcast
from datastructures import (
    IntegerField,
    BooleanField,
    RealField,
    TrimmedField,
    ByteRange,
    convert_column,
    format_scientific,
)
from value_timing import header, measure


struct _Input(Movable):
    var data: List[UInt8]
    var ranges: List[ByteRange]

    def __init__(out self):
        self.data = [91]
        self.ranges = List[ByteRange]()

    def add(mut self, field: StringSpan):
        var start = len(self.data)
        self.data.extend(field.as_bytes())
        self.ranges.append(ByteRange(start, len(self.data)))
        self.data.append(44)


def _integer[w: Int](src: _Input) raises:
    var data = ImmSpan(src.data)
    var ranges = ImmSpan(src.ranges)

    def parse() raises {data, ranges} -> UInt64:
        var s = UInt64(0)
        var policy = IntegerField[.int64, w]()
        for r in ranges:
            s += UInt64(policy.convert(data[r.start : r.stop]))
        return s

    def column() raises {data, ranges} -> UInt64:
        var items = convert_column(data, ranges, IntegerField[.int64, w]())
        keep(items)
        var s = UInt64(0)
        for item in items:
            if item:
                s += UInt64(item.value())
        return s

    for j in range(-2, 7):
        measure(0, len(ranges), w, j, parse)
        measure(4, len(ranges), w, j, column)


def _other(
    flags: _Input, reals: _Input, mixed: _Input, floats: ImmSpan[Float64, _]
) raises:
    var fb = ImmSpan(flags.data)
    var fr = ImmSpan(flags.ranges)
    var rb = ImmSpan(reals.data)
    var rr = ImmSpan(reals.ranges)
    var mb = ImmSpan(mixed.data)
    var mr = ImmSpan(mixed.ranges)

    def boolean() raises {fb, fr} -> UInt64:
        var s = UInt64(0)
        for r in fr:
            s += UInt64(BooleanField().convert(fb[r.start : r.stop]))
        return s

    def real() raises {rb, rr} -> UInt64:
        var s = UInt64(0)
        for r in rr:
            s += bitcast[.uint64](RealField().convert(rb[r.start : r.stop]))
        return s

    def lazy() raises {mb, mr} -> UInt64:
        var s = UInt64(0)
        var policy = TrimmedField(IntegerField[.int64]())
        var calls = 0

        def missing() {mut calls} -> Int64:
            calls += 1
            return -73

        for r in mr:
            s += UInt64(policy.value_or_else(mb[r.start : r.stop], missing))
        return s + UInt64(calls)

    def scientific() raises {floats} -> UInt64:
        var s = UInt64(0)
        for x in floats:
            var y = format_scientific(black_box(x))
            keep(y)
            var b = y.as_bytes()
            s += UInt64(len(b)) + UInt64(b[0]) + UInt64(b[len(b) - 1])
        return s

    for j in range(-2, 7):
        measure(1, len(fr), 1, j, boolean)
        measure(2, len(rr), 1, j, real)
        measure(3, len(mr), 1, j, lazy)
        measure(5, len(floats), 1, j, scientific)


def main() raises:
    header()
    for n in [19, 257, 2053]:
        var ints = _Input()
        var flags = _Input()
        var reals = _Input()
        var mixed = _Input()
        var floats = List[Float64](capacity=n)
        for i in range(n):
            var v = (12345678901234567 + i * 98765432109) * (-1 if i % 2 else 1)
            var s = String(t"{v}")
            ints.add(s)
            flags.add("001" if i % 3 else "-00")
            reals.add(s + "e-18")
            if i % 7:
                mixed.add(String("  ") + s + "\r\n")
            else:
                mixed.add(" missing ")
            floats.append(Float64(97 * i - 113) / 8192)
        comptime for w in [1, 8, 16, 32]:
            _integer[w](ints)
        _other(flags, reals, mixed, floats)
