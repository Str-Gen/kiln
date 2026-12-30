from datastructures import (
    ArchiveTable,
    ArchiveScalar,
    ArchiveReader,
    ArchiveWriter,
)


def main() raises:
    comptime C = ArchiveTable[ArchiveScalar[.uint16], ArchiveScalar[.int32]]
    var table = C.Value()
    table[12] = -7
    table[31] = 11
    var w = ArchiveWriter()
    w.put[C](table)
    var r = ArchiveReader(w.bytes())
    var got = r.get[C]()
    print(len(got), got[12], got[31])
