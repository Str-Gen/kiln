"""A move-only field for testing composite archive rollback."""
from datastructures import (
    ArchiveCodec,
    ArchiveReader,
    ArchiveWriter,
    ArchiveSequence,
    ArchiveScalar,
    ArchiveError,
)

comptime U = ArchiveScalar[.uint8]


@fieldwise_init
struct Blob(Movable):
    var data: List[UInt8]


struct BlobCodec(ArchiveCodec):
    comptime Value = Blob
    comptime min_size = 4

    @staticmethod
    def write(mut w: ArchiveWriter, value: Blob) raises ArchiveError:
        w.put[ArchiveSequence[U]](value.data)

    @staticmethod
    def read(mut r: ArchiveReader[_]) raises ArchiveError -> Blob:
        return Blob(r.get[ArchiveSequence[U]]())
