from std.sys import Endian
from datastructures import ArchiveReader, ArchiveWriter, ArchiveScalar


def main() raises:
    comptime Port = ArchiveScalar[.uint16, Endian.big]
    var writer = ArchiveWriter()
    writer.put[Port](8080)
    writer.put[ArchiveScalar[.float32]](0.5)
    var reader = ArchiveReader(writer.bytes())
    print(reader.get[Port](), reader.get[ArchiveScalar[.float32]]())
