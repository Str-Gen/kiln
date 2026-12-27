from std.collections import Span
from std.bit import byte_swap
from std.sys import Endian
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    load_integers,
    store_integers,
    load_integer,
    store_integer,
    swap_byte_order,
    EndianError,
    RecordCursor,
    RecordWriter,
)


def test_offset_and_bit_pattern() raises:
    var raw = List[UInt8](length=37, fill=0x5A)
    var value = UInt128(0)
    for i in range(128):
        value = (value << 1) | UInt128(i % 3 != 0)
        store_integer[.uint128, .little](raw, value, 1)
        store_integer[.int128, .big](raw, Int128(value), 19)
        assert_true(load_integer[.uint128, .big](raw, 1) == byte_swap(value))
        assert_true(load_integer[.int128, .big](raw, 19) == Int128(value))
        for j in range(16):
            var b = UInt8(value >> UInt128(8 * j))
            assert_equal(raw[1 + j], b)
            assert_equal(raw[34 - j], b)
    for i in [0, 17, 18, 35, 36]:
        assert_equal(raw[i], UInt8(0x5A))


def test_short_fields_do_not_write() raises:
    var raw = List[UInt8](length=19, fill=12)
    var original = raw.copy()
    for i in [-1, 4, 19, Int.max]:
        with assert_raises[EndianError]():
            _ = load_integer[.uint128, .big](raw, i)
        with assert_raises[EndianError]():
            store_integer[.int128, .little](raw, Int128.min, i)
    with assert_raises[EndianError]():
        swap_byte_order[128](raw)
    assert_equal(raw, original)


def test_scalar_and_group_swap() raises:
    var raw = List[UInt8](length=16 * 19 + 2, fill=0)
    for i in range(len(raw)):
        raw[i] = UInt8(17 * i + 91)
    var expected = raw.copy()
    swap_byte_order[128](Span(expected)[1 : len(raw) - 1])
    comptime for w in [1, 2, 4, 8]:
        var data = raw.copy()
        swap_byte_order[128, w](Span(data)[1 : len(raw) - 1])
        assert_equal(data, expected)
        swap_byte_order[128, w](Span(data)[1 : len(raw) - 1])
        assert_equal(data, raw)


def test_records() raises:
    var raw = List[UInt8](length=16, fill=0)
    store_integer[.int128, .big](raw, Int128.min)
    var c = RecordCursor()
    assert_true(c.read[.int128, .big](raw) == Int128.min)
    with assert_raises[EndianError]():
        _ = c.read[.int128, .big](raw)
    assert_equal(c.position(), 16)
    var w = RecordWriter(limit=16)
    w.write[.uint128, .little](UInt128.max)
    with assert_raises[EndianError]():
        w.write[.int128, .big](Int128.min)
    assert_equal(len(w), 16)


def _batch[d: DType, order: Endian, w: Int]() raises:
    for count in range(35):
        var words = List[Scalar[d]]()
        var bytes = List[UInt8](length=count * 16 + 3, fill=0x5D)
        var expect = bytes.copy()
        for i in range(count):
            var x = (
                (UInt128(i + 2) << 121)
                | (UInt128(i + 1) << 61)
                | UInt128(i * 131)
            )
            if i == 0:
                x = UInt128.max
            elif i == 1:
                x = UInt128(1) << 127
            words.append(Scalar[d](x))
            for j in range(16):
                var offset = j if order == Endian.little else 15 - j
                expect[1 + i * 16 + offset] = UInt8(x >> UInt128(8 * j))
        store_integers[d, order, w](bytes, words, 1)
        assert_equal(bytes, expect)
        var end = 1 + 16 * count
        var decoded = load_integers[d, order, w](bytes[1:end])
        assert_equal(len(decoded), count)
        var c = RecordCursor(1)
        var group = c.read_many[d, order, w](bytes, count)
        assert_equal(c.position(), end)
        for i in range(count):
            assert_true(decoded[i] == words[i])
            assert_true(group[i] == words[i])
        with assert_raises[EndianError]():
            _ = c.read_many[d, order, w](bytes, 1)
        assert_equal(c.position(), end)
        var writer = RecordWriter(limit=16 * count)
        writer.write_many[d, order, w](words)
        assert_equal(len(writer), 16 * count)
        if count:
            with assert_raises[EndianError]():
                store_integers[d, order, w](bytes, words, 4)
            assert_equal(bytes, expect)


def test_batches_and_record_groups() raises:
    comptime for order in [Endian.big, Endian.little]:
        comptime for w in [1, 2, 4, 8, 16]:
            _batch[.int128, order, w]()
            _batch[.uint128, order, w]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
