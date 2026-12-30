from datastructures import (
    ArchiveWriter,
    ArchiveReader,
    ArchivePair,
    ArchiveScalar,
)


def main() raises:
    comptime Entry = ArchivePair[ArchiveScalar[.uint16], ArchiveScalar[.int8]]
    var w = ArchiveWriter()
    w.put[Entry]((UInt16(257), Int8(-2)))
    var r = ArchiveReader(w.bytes())
    var entry = r.get[Entry]()
    print(entry[0], entry[1])
