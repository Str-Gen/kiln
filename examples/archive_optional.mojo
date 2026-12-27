from datastructures import (
    ArchiveReader,
    ArchiveWriter,
    ArchiveScalar,
    ArchiveOptional,
)


def main() raises:
    comptime Field = ArchiveOptional[ArchiveScalar[.uint64]]
    var writer = ArchiveWriter()
    writer.put[Field](None)
    writer.put[Field](Optional[UInt64](123))
    var reader = ArchiveReader(writer.bytes())
    print(reader.get[Field]().or_else(0), reader.get[Field]().or_else(0))
