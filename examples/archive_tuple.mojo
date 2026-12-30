from datastructures import (
    ArchiveTuple,
    ArchiveScalar,
    ArchiveWriter,
    ArchiveReader,
    ArchiveOptional,
)


def main() raises:
    comptime U = ArchiveScalar[.uint16]
    comptime Row = ArchiveTuple[U, ArchiveScalar[.int8], ArchiveOptional[U]]
    var w = ArchiveWriter()
    w.put[Row]((UInt16(11), Int8(-2), Optional[UInt16](80)))
    var r = ArchiveReader(w.bytes())
    var row = r.get[Row]()
    print(row[0], row[1], row[2].value())
