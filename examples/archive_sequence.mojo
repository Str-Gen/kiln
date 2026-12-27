from std.sys import Endian
from datastructures import (
    ArchiveReader,
    ArchiveWriter,
    ArchiveScalar,
    ArchiveSequence,
    ArchiveIntegers,
)


def main() raises:
    var values: List[Int32] = [2, 3, 5, 7, 11]
    var writer = ArchiveWriter()
    writer.put[ArchiveIntegers[.int32, Endian.little, 4]](values)
    var reader = ArchiveReader(writer.bytes(), max_items=5)
    print(reader.get[ArchiveSequence[ArchiveScalar[.int32]]]())
