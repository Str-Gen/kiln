"""Compare general and bulk codecs for versioned values and optional lists."""
from std.benchmark import keep
from std.sys import Endian
from datastructures import (
    ArchiveWriter,
    ArchiveReader,
    ArchiveSequence,
    ArchiveScalar,
    ArchiveRecord,
    ArchiveIntegers,
    ArchiveOptional,
    ArchiveCodec,
)
from value_timing import header, measure


def _cases[
    C: ArchiveCodec, width: Int
](v: C.Value, n: Int) raises where C.Value == List[Int32]:
    comptime Frame = ArchiveRecord[C, 42, 7]
    var writer = ArchiveWriter()
    writer.put[Frame](v)
    var bytes = writer^.finish()

    def read() raises {bytes, n} -> UInt64:
        var reader = ArchiveReader(bytes)
        var result = reader.get[Frame]()
        ref a = rebind[List[Int32]](result)
        keep(a)
        return UInt64(a[n - 1]) + UInt64(len(a))

    def both() raises {v, n} -> UInt64:
        var w = ArchiveWriter()
        w.put[Frame](v)
        keep(w)
        var reader = ArchiveReader(w.bytes())
        var result = reader.get[Frame]()
        ref a = rebind[List[Int32]](result)
        keep(a)
        return UInt64(a[n - 1]) + UInt64(len(a))

    for j in range(-2, 7):
        measure(0, n, width, j, both)
        measure(1, n, width, j, read)


def _run(n: Int) raises:
    var values = List[Int32](capacity=n)
    var maybe = List[Optional[Int32]](capacity=n)
    var s = UInt64(20261227)
    for i in range(n):
        s = s * 6364136223846793005 + 1442695040888963407
        var v = Int32(s >> 33)
        values.append(v)
        if i % 3:
            maybe.append(Optional[Int32](v))
        else:
            maybe.append(None)

    _cases[ArchiveSequence[ArchiveScalar[.int32]], 0](values, n)
    comptime for j in range(5):
        comptime w = 1 << j
        _cases[ArchiveIntegers[.int32, Endian.little, w], w](values, n)

    comptime Entries = ArchiveSequence[ArchiveOptional[ArchiveScalar[.int32]]]

    def optional() raises {maybe, n} -> UInt64:
        var writer = ArchiveWriter()
        writer.put[Entries](maybe)
        keep(writer)
        var reader = ArchiveReader(writer.bytes())
        var result = reader.get[Entries]()
        keep(result)
        return UInt64(result[n - 2].or_else(0)) + UInt64(len(result))

    for j in range(-2, 7):
        measure(2, n, 0, j, optional)


def main() raises:
    header()
    for n in [7, 65, 257, 1027, 4099]:
        _run(n)
