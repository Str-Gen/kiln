"""Independent wire fixtures, all truncations and rollback after partial work."""

from std.bit import byte_swap
from std.collections import Array, ImmSpan
from std.sys import Endian
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    UUID,
    UUIDError,
    UUIDVariant,
    EndianError,
    RecordCursor,
    RecordWriter,
    load_integer,
)


def _wire() -> List[UInt8]:
    return [
        52,
        18,
        255,
        255,
        254,
        239,
        205,
        171,
        137,
        255,
        255,
        255,
        255,
        255,
        255,
        255,
        248,
        5,
        0,
        65,
        0,
        255,
        42,
        128,
        170,
        85,
    ]


def _encode(mut writer: RecordWriter) raises EndianError:
    writer.write[.uint16, .little](0x1234)
    writer.write[.int32, .big, bits=24](-2)
    writer.write[.uint32, .little](0x89ABCDEF)
    writer.write[.int64, .big](-8)
    var payload: List[UInt8] = [65, 0, 255, 42, 128]
    writer.write_payload[.little, bits=16](payload)
    writer.write[.uint16, .big](0xAA55)


def _decode(
    mut cursor: RecordCursor, data: ImmSpan[UInt8, _]
) raises EndianError -> List[UInt8]:
    def body(mut trial: RecordCursor) raises EndianError {data} -> List[UInt8]:
        var tag = trial.read[.uint16, .little](data)
        var delta = trial.read[.int32, .big, bits=24](data)
        var key = trial.read[.uint32, .little](data)
        var offset = trial.read[.int64, .big](data)
        var view = trial.read_payload[.little, bits=16](data)
        var sentinel = trial.read[.uint16, .big](data)
        if (
            tag != 0x1234
            or delta != -2
            or key != 0x89ABCDEF
            or offset != -8
            or sentinel != 0xAA55
        ):
            raise EndianError.partial_field
        var owned = List[UInt8]()
        owned.extend(view)
        return owned^

    return cursor.read_record[List[UInt8]](body)


def test_record_cursor_all_cuts_and_guards() raises:
    var expected = _wire()
    for pad in range(9):
        var source = List[UInt8](length=pad, fill=17)
        source.extend(Span(expected))
        source.append(99)
        for cut in range(len(expected) + 1):
            var dest = List[UInt8](length=len(source), fill=227)
            var reader = RecordCursor(pad)
            var writer = RecordCursor(pad)
            var limit = pad + cut
            if cut < len(expected):
                with assert_raises(error=EndianError.out_of_bounds):
                    _ = _decode(reader, Span(source)[:limit])
                with assert_raises(error=EndianError.out_of_bounds):
                    writer.write_record(Span(dest)[:limit], _encode)
                assert_equal(reader.position(), pad)
                assert_equal(writer.position(), pad)
                assert_equal(dest, List[UInt8](length=len(source), fill=227))
            # Retry a failed record with complete input and output capacity.
            var payload = _decode(reader, Span(source)[: pad + len(expected)])
            assert_equal(payload, [65, 0, 255, 42, 128])
            writer.write_record(Span(dest)[: pad + len(expected)], _encode)
            assert_equal(reader.position(), pad + len(expected))
            assert_equal(writer.position(), reader.position())
            assert_true(Span(dest)[pad : reader.position()] == Span(expected))
            for i in range(pad):
                assert_equal(dest[i], 227)
            assert_equal(dest[reader.position()], 227)


def test_record_cursor_late_errors_and_prior_records() raises:
    var data = List[UInt8](length=2 * len(_wire()), fill=9)
    var cursor = RecordCursor()
    cursor.write_record(data, _encode)
    var before = data.copy()

    def fail(mut writer: RecordWriter) raises EndianError:
        writer.write[.int16, .big](-42)
        writer.write[.int32, .little, bits=24](8388608)

    with assert_raises(error=EndianError.out_of_range):
        cursor.write_record(data, fail)
    assert_equal(data, before)
    assert_equal(cursor.position(), len(_wire()))

    def reject(mut writer: RecordWriter) raises EndianError:
        _encode(writer)
        raise EndianError.partial_field

    with assert_raises(error=EndianError.partial_field):
        cursor.write_record(data, reject)
    assert_equal(data, before)
    assert_equal(cursor.position(), len(_wire()))
    cursor.write_record(data, _encode)
    var reader = RecordCursor()
    _ = _decode(reader, data)
    data[len(data) - 1] ^= 1
    with assert_raises(error=EndianError.partial_field):
        _ = _decode(reader, data)
    assert_equal(reader.position(), len(_wire()))
    data[len(data) - 1] ^= 1
    _ = _decode(reader, data)
    assert_equal(reader.position(), len(data))


def _payload[order: Endian, bits: Int](n: Int) raises:
    var payload = List[UInt8]()
    for i in range(n):
        payload.append(UInt8(i))

    def emit(mut writer: RecordWriter) raises EndianError {payload}:
        writer.write_payload[order, bits=bits](payload)

    var data = List[UInt8](length=bits // 8 + n, fill=238)
    var output = RecordCursor()
    if bits == 16 and n > 65535:
        with assert_raises(error=EndianError.out_of_range):
            output.write_record(data, emit)
        assert_equal(output.position(), 0)
        assert_equal(data, List[UInt8](length=len(data), fill=238))
        return
    output.write_record(data, emit)
    assert_equal(output.position(), len(data))
    for j in range(bits // 8):
        var k = j if order == Endian.little else bits // 8 - 1 - j
        assert_equal(data[k], UInt8(n >> (8 * j)))
    var input = RecordCursor()
    with assert_raises(error=EndianError.out_of_bounds):
        _ = input.read_payload[order, bits=bits](Span(data)[: len(data) - 1])
    assert_equal(input.position(), 0)
    var view = input.read_payload[order, bits=bits](data)
    assert_true(view == Span(payload))
    assert_equal(input.position(), len(data))


def test_record_cursor_payload_widths_and_endianness() raises:
    comptime for order in [Endian.little, Endian.big]:
        comptime for bits in [16, 24, 32, 40, 48, 56, 64]:
            for n in [0, 1, 255, 256, 65535, 65536]:
                _payload[order, bits](n)


def test_record_cursor_bad_lengths_empty_and_scalar_overlap() raises:
    var buf = List[UInt8](length=8, fill=255)
    with assert_raises(error=EndianError.out_of_bounds):
        _ = RecordCursor(-1)
    var cursor = RecordCursor()
    with assert_raises(error=EndianError.out_of_bounds):
        _ = cursor.read_payload[.little, bits=64](buf)
    assert_equal(cursor.position(), 0)
    buf[0] = 0
    var big = cursor.read[.uint32, .big](buf)
    assert_equal(big, byte_swap(load_integer[.uint32, .little](buf)))
    assert_equal(cursor.position(), 4)
    with assert_raises(error=EndianError.out_of_bounds):
        _ = cursor.read[.uint64, .little](buf)
    assert_equal(cursor.position(), 4)

    def empty(mut writer: RecordWriter) raises EndianError:
        _ = len(writer)

    cursor.write_record(Span(buf)[:4], empty)
    assert_equal(cursor.position(), 4)
    var far = RecordCursor(Int.max)
    with assert_raises(error=EndianError.out_of_bounds):
        far.write_record(buf, empty)
    with assert_raises(error=EndianError.out_of_bounds):
        _ = far.read_payload[.big](buf)
    assert_equal(far.position(), Int.max)


def _hex_model(data: ImmSpan[UInt8, _]) -> String:
    var text = String()
    for i in range(len(data)):
        if i == 4 or i == 6 or i == 8 or i == 10:
            text.write("-")
        if data[i] < 16:
            text.write("0")
        text.write(hex(data[i], prefix=""))
    return text^


def _check_uuid(data: ImmSpan[UInt8, _]) raises:
    var expected = _hex_model(data)
    var id = UUID(from_bytes=data)
    assert_equal(String(id), expected)
    assert_equal(UUID(expected), id)
    assert_equal(UUID(expected.upper()), id)
    var bytes = id.to_bytes()
    assert_true(Span(bytes) == data)
    var position = 0
    for i in range(16):
        if i == 4 or i == 6 or i == 8 or i == 10:
            position += 1
        var token = expected[byte = position : position + 2]
        assert_equal(atol(token, 16), Int(bytes[i]))
        position += 2
    assert_equal(id.version(), Int(data[6]) // 16)
    var top = Int(data[8])
    if top < 128:
        assert_equal(id.variant(), UUIDVariant.ncs)
    elif top < 192:
        assert_equal(id.variant(), UUIDVariant.rfc)
    elif top < 224:
        assert_equal(id.variant(), UUIDVariant.microsoft)
    else:
        assert_equal(id.variant(), UUIDVariant.reserved)


def test_uuid_every_bit_and_variant() raises:
    var bytes = Array[UInt8, 16](fill=0)
    _check_uuid(Span(bytes))
    for bit in range(128):
        bytes[bit // 8] = UInt8(1 << (bit % 8))
        _check_uuid(Span(bytes))
        bytes[bit // 8] = 0
    for version in range(16):
        for variant in range(256):
            bytes[6] = UInt8(version * 16 + 15)
            bytes[8] = UInt8(variant)
            _check_uuid(Span(bytes))
    bytes = {fill = 255}
    _check_uuid(Span(bytes))


def test_uuid_canonical_order_and_independence() raises:
    var text = String("00112233-4455-6677-8899-aAbBcCdDeEfF")
    var id = UUID(text)
    assert_equal(String(id), text.lower())
    var bytes = id.to_bytes()
    for i in range(16):
        assert_equal(bytes[i], UInt8(17 * i))
    var copy = UUID(from_bytes=Span(bytes))
    bytes[6] = 0
    assert_equal(copy, id)
    assert_equal(id.version(), 6)
    assert_equal(id.variant(), UUIDVariant.rfc)
    var next = UUID(from_bytes=Span(bytes))
    assert_true(next != id)


def test_uuid_reject_noncanonical_lengths_and_symbols() raises:
    var text = String("00112233-4455-6677-8899-aabbccddeeff")
    for n in range(36):
        with assert_raises(error=UUIDError.invalid_length()):
            _ = UUID(text[byte=:n])
    for n in [0, 1, 15, 17, 36]:
        var bytes = List[UInt8](length=n, fill=0)
        with assert_raises(error=UUIDError.invalid_length()):
            _ = UUID(from_bytes=bytes)
    with assert_raises(error=UUIDError.invalid_length()):
        _ = UUID(String("{") + text + "}")
    with assert_raises(error=UUIDError.invalid_length()):
        _ = UUID("00112233445566778899aabbccddeeff")
    for i in range(36):
        for c in [0, 32, 47, 58, 64, 71, 96, 103, 127]:
            var raw = List[UInt8]()
            raw.extend(text.as_bytes())
            raw[i] = UInt8(c)
            var bad = String(from_utf8=Span(raw))
            with assert_raises(error=UUIDError.invalid_character(i)):
                _ = UUID(bad)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
