"""Check wire bytes independently in both directions."""
from std.bit import byte_swap
from std.sys import Endian, bit_width_of, simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    EndianError,
    load_integer,
    store_integer,
    swap_byte_order,
)


def test_literal_fields() raises:
    var data: List[UInt8] = [0x80, 0, 0, 1, 0x55, 0xAA, 0xFE, 0xFF]
    assert_equal(load_integer[.int16, .big](data), Int16.min)
    assert_equal(load_integer[.uint32, .big](data), UInt32(0x80000001))
    assert_equal(load_integer[.int64, .big](data), Int64.min + 0x155AAFEFF)
    assert_equal(
        load_integer[.uint64, .little](data), UInt64(0xFFFEAA5501000080)
    )
    assert_equal(load_integer[.int32, .big, bits=24](data), Int32(-8388608))
    assert_equal(load_integer[.int32, .little, bits=24](data, 5), Int32(-342))
    store_integer[.int32, .big, bits=24](data, -2, 2)
    assert_equal(data, [128, 0, 255, 255, 254, 170, 254, 255])


def _check[d: DType, order: Endian, bits: Int = bit_width_of[d]()]() raises:
    comptime n = bits // 8
    var state = UInt64(20261221)
    for offset in range(max(64, simd_width_of[UInt8]())):
        for mode in range(7):
            var data = List[UInt8](length=offset + n + 1, fill=0x5A)
            var wire = Array[UInt8, n](fill=0)
            var raw = UInt64(0)
            for i in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                var b = UInt8(state >> 56)
                if mode == 0:
                    b = 0
                elif mode == 1:
                    b = 255
                elif mode == 2:
                    b = 128 if i == n - 1 else 0
                elif mode == 3:
                    b = 127 if i == n - 1 else 255
                elif mode == 4:
                    b = 170 if i % 2 else 85
                var j = i if order == Endian.little else n - 1 - i
                data[offset + j] = b
                wire[j] = b
                raw |= UInt64(b) << UInt64(8 * i)
            var value = load_integer[d, order, bits=bits](data, offset)
            comptime if bits == 24:
                var expected = Int(raw)
                comptime if d == DType.int32:
                    if expected >= 8388608:
                        expected -= 16777216
                assert_equal(Int(value), expected)
            else:
                assert_equal(value, Scalar[d].from_bytes[endian=order](wire))
                assert_equal(value, byte_swap(byte_swap(value)))
                comptime other = Endian.little if order == Endian.big else Endian.big
                assert_equal(
                    byte_swap(value), load_integer[d, other](data, offset)
                )
            var out_bytes = List[UInt8](length=len(data), fill=0x5A)
            store_integer[d, order, bits=bits](out_bytes, value, offset)
            for i in range(n):
                var j = i if order == Endian.little else n - 1 - i
                assert_equal(
                    out_bytes[offset + j], UInt8((raw >> UInt64(8 * i)) & 255)
                )
            assert_equal(out_bytes, data)
    var buffer = List[UInt8](length=n, fill=99)
    var saved = buffer.copy()
    for off in [Int.min, -1, 1, n, Int.max]:
        with assert_raises(error=EndianError.out_of_bounds):
            _ = load_integer[d, order, bits=bits](buffer, off)
        with assert_raises(error=EndianError.out_of_bounds):
            store_integer[d, order, bits=bits](buffer, 0, off)
        assert_equal(buffer, saved)
    for k in range(n):
        with assert_raises(error=EndianError.out_of_bounds):
            store_integer[d, order, bits=bits](Span(buffer)[:k], 0)
        with assert_raises(error=EndianError.out_of_bounds):
            _ = load_integer[d, order, bits=bits](Span(buffer)[:k])
        assert_equal(buffer, saved)


def test_offsets_and_models() raises:
    comptime for order in [Endian.big, Endian.little]:
        comptime for d in [
            DType.uint16,
            DType.int16,
            DType.uint32,
            DType.int32,
            DType.uint64,
            DType.int64,
        ]:
            _check[d, order]()
        _check[.int32, order, 24]()
        _check[.uint32, order, 24]()


def test_rejected_stores() raises:
    var data: List[UInt8] = [1, 2, 3, 4, 5]
    var saved = data.copy()
    comptime for order in [Endian.big, Endian.little]:
        for x in [Int32.min, Int32(-8388609), Int32(8388608), Int32.max]:
            with assert_raises(error=EndianError.out_of_range):
                store_integer[.int32, order, bits=24](data, x, 1)
            assert_equal(data, saved)
        for y in [UInt32(16777216), UInt32.max]:
            with assert_raises(error=EndianError.out_of_range):
                store_integer[.uint32, order, bits=24](data, y, 1)
            assert_equal(data, saved)
        with assert_raises(error=EndianError.out_of_bounds):
            store_integer[.uint32, order, bits=24](data, UInt32.max, 3)
        assert_equal(data, saved)


def _bulk[bits: Int, width: Int](offset: Int, count: Int) raises:
    comptime n = bits // 8
    var a = List[UInt8]()
    for i in range(n * count + offset + 1):
        a.append(UInt8((i * 37 + 3) % 256))
    var saved = a.copy()
    var expected = a.copy()
    for i in range(n * count):
        expected[offset + i] = saved[offset + i // n * n + n - 1 - i % n]
    swap_byte_order[bits, width](Span(a)[offset : len(a) - 1])
    assert_equal(a, expected)
    swap_byte_order[bits, width](Span(a)[offset : len(a) - 1])
    assert_equal(a, saved)
    with assert_raises(error=EndianError.partial_field):
        swap_byte_order[bits, width](Span(a)[offset:])
    assert_equal(a, saved)


def test_bulk() raises:
    comptime for bits in [16, 24, 32, 64]:
        comptime native = simd_width_of[UInt8]() // (
            bits // 8
        ) if bits != 24 else 1
        comptime for w in [1, 2, 4, 8, native]:
            for count in range(68):
                _bulk[bits, w](1, count)
            for offset in range(max(64, simd_width_of[UInt8]())):
                _bulk[bits, w](offset, 2 * w + 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
