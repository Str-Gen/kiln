"""Timed whole-message encoding and table reconstruction with fresh storage."""
from std.benchmark import keep
from std.testing import assert_equal
from datastructures import (
    ArchiveWriter,
    ArchiveReader,
    ArchiveScalar,
    ArchivePair,
    ArchiveTuple,
    ArchiveVariant,
    ArchiveTable,
)
from value_timing import header, measure

comptime U = ArchiveScalar[.uint32]
comptime B = ArchiveScalar[.uint8]
comptime P = ArchivePair[U, U]
comptime Row = ArchiveTuple[U, B, U]
comptime Choice = ArchiveVariant[B, U]
comptime Table = ArchiveTable[U, U]


def _case[mode: Int](n: Int) raises:
    var pairs = List[P.Value](capacity=n)
    var rows = List[Row.Value](capacity=n)
    var choices = List[Choice.Value](capacity=n)
    var entries = Table.Value()
    for i in range(n):
        var x = UInt32(i)
        var y = x * 2654435761 + 9
        pairs.append((x, y))
        rows.append((x, UInt8(y), y))
        if i % 2:
            choices.append(Choice.Value(UInt8(y)))
        else:
            choices.append(Choice.Value(y))
        entries[x] = y
    var source = ArchiveWriter()
    source.put[Table](entries)
    var data = source^.finish()

    def run() raises {pairs, rows, choices, entries, data, n} -> UInt64:
        comptime if mode == 4:
            var r = ArchiveReader(data, max_items=n)
            var d = r.get[Table]()
            keep(d)
            var h = UInt64(len(d)) * 257 + UInt64(d[0])
            h = h * 257 + UInt64(d[UInt32(n // 2)])
            return h * 257 + UInt64(d[UInt32(n - 1)])
        else:
            var writer = ArchiveWriter()
            comptime if mode == 3:
                writer.put[Table](entries)
            else:
                for i in range(n):
                    comptime if mode == 0:
                        writer.put[P](pairs[i])
                    elif mode == 1:
                        writer.put[Row](rows[i])
                    else:
                        writer.put[Choice](choices[i])
            var bytes = writer^.finish()
            keep(bytes)
            var k = len(bytes)
            var h = UInt64(k) * 257 + UInt64(bytes[0])
            h = h * 257 + UInt64(bytes[k // 2])
            return h * 257 + UInt64(bytes[k - 1])

    var reader = ArchiveReader(data, max_items=n)
    assert_equal(reader.get[Table](), entries)
    var reps = max(2, 8192 // n)
    for sample in range(-2, 7):
        measure(mode, n, 1, sample, run, repetitions=reps)


def main() raises:
    header()
    for n in [1, 37, 1025, 16387]:
        comptime for mode in range(5):
            _case[mode](n)
