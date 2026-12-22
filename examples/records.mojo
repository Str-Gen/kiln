"""Stage and consume a length-prefixed record in a caller-owned buffer."""

from datastructures import UUID, EndianError, RecordCursor, RecordWriter


def main() raises:
    var buffer = List[UInt8](length=32, fill=0)
    var output = RecordCursor()

    def encode(mut out_record: RecordWriter) raises EndianError:
        out_record.write[.uint16, .little](42)
        out_record.write_payload[.big, bits=16](StringSpan("kiln").as_bytes())

    output.write_record(buffer, encode)
    print(output.position())  # 8
    var input = RecordCursor()

    def decode(
        mut record: RecordCursor,
    ) raises EndianError {buffer} -> Tuple[UInt16, Int]:
        var tag = record.read[.uint16, .little](buffer)
        var bytes = record.read_payload[.big, bits=16](buffer)
        return tag, len(bytes)

    print(input.read_record[Tuple[UInt16, Int]](decode))  # (42, 4)
    print(input.position())  # 8
    var id = UUID("00112233-4455-6677-8899-aabbccddeeff")
    var bytes = id.to_bytes()
    print(id.version(), id.variant())  # 6, RFC variant
    print(UUID(from_bytes=Span(bytes)))
