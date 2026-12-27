"""Bounded transfers, literal runs and mixed newline conventions."""
from std.benchmark import keep
from std.collections import ImmSpan, MutSpan
from datastructures import (
    ByteSource,
    ByteSink,
    NewlineFilter,
    LineEnding,
    StreamCounter,
    SeekOrigin,
    copy_filtered,
    copy_bytes,
    tee_bytes,
)
from value_timing import header, measure


def _bytes(n: Int, period: Int) -> List[UInt8]:
    var buffer = List[UInt8](capacity=n + 1)
    buffer.append(91)
    for i in range(n):
        var c = UInt8(65 + (7 * i) % 25)
        if i % period == 0:
            c = 13 if i % 3 else 10
        elif i % period == 1 and (i // period) % 3 == 1:
            c = 10
        buffer.append(c)
    return buffer^


def _score(bytes: ImmSpan[UInt8, _], n: Int) -> UInt64:
    return (
        UInt64(n)
        + UInt64(bytes[0])
        + UInt64(bytes[n // 2])
        + UInt64(bytes[n - 1])
    )


def _filters[
    w: Int
](bytes: ImmSpan[UInt8, _], buffer: MutSpan[UInt8, _], mode: Int) raises:
    def counter() raises {bytes} -> UInt64:
        var c = StreamCounter()
        c.feed[w](bytes)
        var r = c.finish()
        keep(r)
        return UInt64(
            r.characters
            + r.lines
            + Int(r.lf > 0) * 3
            + Int(r.cr > 0) * 5
            + Int(r.crlf > 0) * 7
            + Int(r.final_newline) * 13
        )

    def convert() raises {bytes, buffer} -> UInt64:
        var f = NewlineFilter(LineEnding.crlf)
        var input = ByteSource(bytes)
        var sink = ByteSink(buffer)
        var z = copy_filtered[w](input, sink, f, block=1024)
        keep(buffer)
        return _score(buffer, z.written)

    for sample in range(-2, 7):
        measure(mode, len(bytes), w, sample, counter)
        measure(mode + 1, len(bytes), w, sample, convert)


def _windows(
    data: ImmSpan[UInt8, _], a: MutSpan[UInt8, _], b: MutSpan[UInt8, _]
) raises:
    def one() raises {data, a} -> UInt64:
        var input = ByteSource(data)
        input.seek(3)
        var sink = ByteSink(a)
        var z = copy_bytes(input, sink, block=1024)
        keep(a)
        return _score(a, z.written)

    def both() raises {data, a, b} -> UInt64:
        var input = ByteSource(data)
        var first = ByteSink(a)
        var second = ByteSink(b)
        var z = tee_bytes(input, first, second, block=1024)
        keep(a)
        keep(b)
        return _score(a, z.written) + _score(b, z.written)

    for sample in range(-2, 7):
        measure(0, len(data), 1, sample, one)
        measure(1, len(data), 1, sample, both)


def main() raises:
    header()
    for n in [37, 1027, 65539]:
        var a = List[UInt8](length=2 * n + 1, fill=0)
        var b = List[UInt8](length=n + 1, fill=0)
        for group in range(3):
            var bytes = _bytes(
                n, 5 if group == 0 else 77 if group == 1 else 2048
            )
            var src = ImmSpan(bytes)[1:]
            var output = MutSpan(a)[1:]
            if not group:
                _windows(src, output, MutSpan(b)[1:])
            comptime for w in [1, 8, 16, 32, 64]:
                _filters[w](src, output, 2 + group * 2)
