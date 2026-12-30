"""Split or select LF lines in fixed records, bulk and chunked."""

from std.benchmark import keep
from std.collections import ImmSpan, MutSpan
from std.testing import assert_equal
from datastructures import (
    LineSplitter,
    LineView,
    LineFilter,
    LinePredicate,
    CopyLine,
    LineBreakPolicy,
)
from value_timing import header, measure


@fieldwise_init
struct DataLine(LinePredicate):
    def accept(mut self, line: LineView[_]) -> Bool:
        return not len(line.data) or line.data[0] != 35


def _score(data: ImmSpan[UInt8, _]) -> UInt64:
    return UInt64(len(data) + 1) + (UInt64(data[0]) if len(data) else 0)


def _consume(data: ImmSpan[UInt8, _]) -> UInt64:
    keep(data)
    if not len(data):
        return 0
    return (
        UInt64(len(data))
        + UInt64(data[0])
        + UInt64(data[len(data) // 2])
        + UInt64(data[len(data) - 1])
    )


def _case[w: Int](text: String, mode: Int) raises:
    var data = text.as_bytes()
    var n = len(data)
    var output = List[UInt8](length=n, fill=0)
    var expected = List[UInt8]()
    for row in text.splitlines():
        var line = row.as_bytes()
        if not len(line) or line[0] != 35:
            expected.extend(line)
            expected.append(10)
    comptime Stream = LineFilter[
        DataLine, CopyLine, LineBreakPolicy.preserve, w
    ]
    var warm = Stream(DataLine(), CopyLine())

    def stdlib() raises {text} -> UInt64:
        var total = UInt64(0)
        var lines = text.splitlines()
        keep(lines)
        for row in lines:
            total += _score(row.as_bytes())
        return total

    def split() raises {data} -> UInt64:
        var reader = LineSplitter[w]()
        var total = UInt64(0)
        var at = 0
        while at < len(data):
            at += reader.feed(data[at:])
            total += _score(reader.current().data)
            reader.advance()
        reader.finish()
        return total

    def whole() raises {mut output, data} -> UInt64:
        var f = Stream(DataLine(), CopyLine())
        var p = f.feed(data, MutSpan(output))
        var end = p.written + f.finish(MutSpan(output)[p.written :])
        keep(output)
        return _consume(ImmSpan(output)[:end])

    def chunks() raises {mut warm, mut output, data} -> UInt64:
        var used = 0
        for at in range(0, len(data), 127):
            var p = warm.feed(
                data[at : min(at + 127, len(data))], MutSpan(output)[used:]
            )
            used += p.written
        keep(output)
        return _consume(ImmSpan(output)[:used])

    assert_equal(split(), stdlib())
    assert_equal(whole(), _consume(ImmSpan(expected)))
    assert_equal(ImmSpan(output)[: len(expected)], ImmSpan(expected))
    assert_equal(chunks(), _consume(ImmSpan(expected)))
    assert_equal(warm.consumed(), n)
    assert_equal(ImmSpan(output)[: len(expected)], ImmSpan(expected))
    var reps = max(2, 8192 // n)
    for sample in range(-2, 7):
        comptime if w == 1:
            measure(mode, n, -1, sample, stdlib, repetitions=reps)
        measure(mode, n, w, sample, split, repetitions=reps)
        measure(mode + 1, n, w, sample, whole, repetitions=reps)
        measure(mode + 2, n, w, sample, chunks, repetitions=reps)


def main() raises:
    header()
    for n in [7, 65, 257, 4099, 65539, 1048583]:
        for pattern in range(2):
            var step = 4093 if pattern else 13
            var data = List[UInt8](length=n, fill=97)
            for i in range(0, n, step):
                if i // step % 3 == 1:
                    data[i] = 35
                data[min(i + step, n) - 1] = 10
            var text = String(unsafe_from_utf8=data)
            comptime for w in [1, 4, 8, 16, 32, 64]:
                _case[w](text, 10 * pattern)
