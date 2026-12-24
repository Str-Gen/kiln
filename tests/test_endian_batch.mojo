"""Packed integer blocks at unaligned addresses and transactional limits."""

from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from std.sys import Endian, bit_width_of
from datastructures import (
    EndianError,
    load_integer,
    store_integer,
    load_integers,
    store_integers,
    swap_byte_order,
    RecordCursor,
    RecordWriter,
)


def _check[
    d: DType, bits: Int, order: Endian, w: Int
](n: Int, start: Int) raises:
    comptime T = Scalar[d]
    comptime size = bits // 8
    var buffer = List[UInt8](length=start + n * size + 1, fill=211)
    var expected = buffer.copy()
    var numbers = List[T]()
    var state = UInt64(437)
    var limit = Int128(1) << Int128(bits)
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        var v = Int128(state) % limit
        if i % 7 == 0:
            v = limit - 1
        elif i % 7 == 1:
            v = limit // 2
        elif i % 7 == 2:
            v = limit // 2 - 1
        elif i % 7 == 3:
            v = 0
        for j in range(size):
            var off = j if order == Endian.little else size - 1 - j
            expected[start + i * size + off] = UInt8(v >> Int128(8 * j))
        if d.is_signed() and v >= limit // 2:
            v -= limit
        numbers.append(T(v))
    store_integers[d, order, w, bits=bits](buffer, numbers, start)
    assert_equal(buffer, expected)
    var end = start + n * size
    var decoded = load_integers[d, order, w, bits=bits](buffer[start:end])
    assert_equal(decoded, numbers)
    if n:
        var scalar = load_integer[d, order, bits=bits](buffer, end - size)
        assert_equal(scalar, numbers[n - 1])
        var field = List[UInt8](length=size, fill=0)
        store_integer[d, order, bits=bits](field, scalar)
        assert_true(Span(field) == buffer[end - size : end])
    swap_byte_order[bits, w](buffer[start:end])
    for i in range(start, end):
        var pos = (i - start) % size
        assert_equal(buffer[i], expected[i + size - 1 - 2 * pos])
    swap_byte_order[bits, w](buffer[start:end])
    assert_equal(buffer, expected)
    with assert_raises(error=EndianError.partial_field):
        _ = load_integers[d, order, w, bits=bits](buffer[start:])
    with assert_raises(error=EndianError.partial_field):
        swap_byte_order[bits, w](buffer[start:])
    assert_equal(buffer, expected)


def _coverage[d: DType, bits: Int]() raises:
    comptime for order in [Endian.big, Endian.little]:
        for n in range(34):
            _check[d, bits, order, 8](n, 1 + n % 5)
        for start in range(64):
            _check[d, bits, order, 4](11, start)
        _check[d, bits, order, 1](35, 0)
        _check[d, bits, order, 2](7, 5)
        _check[d, bits, order, 16](33, 1)


def test_all_field_formats() raises:
    _coverage[.int16, 16]()
    _coverage[.uint16, 16]()
    comptime for bits in [24, 32]:
        _coverage[.int32, bits]()
        _coverage[.uint32, bits]()
    comptime for bits in [40, 48, 56, 64]:
        _coverage[.int64, bits]()
        _coverage[.uint64, bits]()


def _reject[d: DType, bits: Int](bad: Scalar[d]) raises:
    var values = List[Scalar[d]](length=19, fill=42)
    var bytes = List[UInt8](length=19 * (bits // 8) + 2, fill=233)
    var saved = bytes.copy()
    for pos in range(len(values)):
        values[pos] = bad
        with assert_raises(error=EndianError.out_of_range):
            store_integers[d, .little, 8, bits=bits](bytes, values, 1)
        assert_equal(bytes, saved)
        values[pos] = 42
    with assert_raises(error=EndianError.out_of_range):
        store_integer[d, .big, bits=bits](bytes, bad, 1)
    values[0] = bad
    for invalid in [-1, 3, Int.max]:
        with assert_raises(error=EndianError.out_of_bounds):
            store_integers[d, .big, 8, bits=bits](bytes, values, invalid)
    assert_equal(bytes, saved)
    store_integers[d, .big, 8, bits=bits](bytes, values[:0], len(bytes))
    assert_equal(bytes, saved)


def test_atomic_validation() raises:
    _reject[.uint32, 24](16777216)
    _reject[.int32, 24](-8388609)
    _reject[.int32, 24](8388608)
    comptime for bits in [40, 48, 56]:
        _reject[.uint64, bits](UInt64(1) << UInt64(bits))
        _reject[.int64, bits](Int64(1) << Int64(bits - 1))
        _reject[.int64, bits](-(Int64(1) << Int64(bits - 1)) - 1)


def test_cursor_staged_commit_and_rollback() raises:
    var src: List[Int64] = [0, -1, 1, 0x1FFFFFFFF, -(Int64(1) << 47)]
    var bad = src.copy()
    bad[4] = Int64(1) << 47
    var bytes = List[UInt8](length=42, fill=88)
    var saved = bytes.copy()
    var cursor = RecordCursor(2)

    def fail(mut r: RecordWriter) raises EndianError {bad}:
        r.write[.uint16, .little](255)
        r.write_many[.int64, .big, 4, bits=48](bad)

    with assert_raises(error=EndianError.out_of_range):
        cursor.write_record(bytes, fail)
    assert_equal(cursor.position(), 2)
    assert_equal(bytes, saved)

    def emit(mut r: RecordWriter) raises EndianError {src}:
        r.write_many[.int64, .big, 4, bits=48](src)
        r.write_payload[.little, bits=40](StringSpan("abc").as_bytes())

    cursor.write_record(bytes, emit)
    assert_equal(cursor.position(), 40)
    var reader = RecordCursor(2)
    for count in [-1, 7, Int.max]:
        with assert_raises(error=EndianError.out_of_bounds):
            _ = reader.read_many[.int64, .big, 4, bits=48](bytes, count)
        assert_equal(reader.position(), 2)
    var got = reader.read_many[.int64, .big, 4, bits=48](bytes, len(src))
    assert_equal(got, src)
    assert_equal(reader.position(), 32)
    assert_true(
        reader.read_payload[.little, bits=40](bytes)
        == StringSpan("abc").as_bytes()
    )
    assert_equal(reader.position(), 40)
    bytes[2] = 222
    assert_equal(got, src)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
