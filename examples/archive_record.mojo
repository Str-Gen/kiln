from datastructures import (
    ArchiveReader,
    ArchiveWriter,
    ArchiveScalar,
    ArchiveRecord,
    ArchiveCodec,
    ArchiveError,
)


@fieldwise_init
struct Reading(Movable):
    var station: UInt16
    var value: Float64


struct ReadingCodec(ArchiveCodec):
    comptime Value = Reading
    comptime min_size = 10

    @staticmethod
    def write(mut writer: ArchiveWriter, value: Reading) raises ArchiveError:
        writer.put[ArchiveScalar[.uint16]](value.station)
        writer.put[ArchiveScalar[.float64]](value.value)

    @staticmethod
    def read(mut reader: ArchiveReader[_]) raises ArchiveError -> Reading:
        var station = reader.get[ArchiveScalar[.uint16]]()
        var value = reader.get[ArchiveScalar[.float64]]()
        return Reading(station, value)


def main() raises:
    comptime Message = ArchiveRecord[ReadingCodec, 42, 2]
    var writer = ArchiveWriter()
    writer.put[Message](Reading(7, 18.75))
    var reader = ArchiveReader(writer.bytes())
    var x = reader.get[Message]()
    print(x.station, x.value)
