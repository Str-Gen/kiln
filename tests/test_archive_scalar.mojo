from std.testing import TestSuite, assert_equal, assert_raises
from std.memory import bitcast
from std.sys import Endian
from datastructures import (
    ArchiveReader,
    ArchiveWriter,
    ArchiveScalar,
    ArchiveError,
    ArchiveCodec,
)


def test_exact_bytes_and_subspans() raises:
    var w = ArchiveWriter()
    w.put[ArchiveScalar[.uint8]](88)
    w.put[ArchiveScalar[.int8]](-3)
    w.put[ArchiveScalar[.int16, Endian.big]](-259)
    w.put[ArchiveScalar[.uint32]](0x01234567)
    w.put[ArchiveScalar[.float32, Endian.big]](-0.5)
    w.put[ArchiveScalar[.int64]](Int64.min)
    var expected: List[UInt8] = [
        88,
        253,
        254,
        253,
        103,
        69,
        35,
        1,
        191,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        128,
    ]
    assert_equal(len(w), 20)
    var bytes = w^.finish()
    assert_equal(bytes, expected)
    var r = ArchiveReader(bytes[1:])
    assert_equal(r.get[ArchiveScalar[.int8]](), Int8(-3))
    assert_equal(r.get[ArchiveScalar[.int16, Endian.big]](), Int16(-259))
    assert_equal(r.get[ArchiveScalar[.uint32]](), UInt32(0x01234567))
    assert_equal(r.get[ArchiveScalar[.float32, Endian.big]](), Float32(-0.5))
    assert_equal(r.get[ArchiveScalar[.int64]](), Int64.min)
    assert_equal(r.remaining(), 0)


def test_all_float_bits_and_endian() raises:
    var s = UInt64(20261227)
    for i in range(4099):
        s = s * 6364136223846793005 + 1442695040888963407
        var u = s
        if i == 0:
            u = UInt64(1) << 63
        elif i == 1:
            u = 0x7FF8000012345678
        var value = bitcast[.float64](u)
        var w = ArchiveWriter()
        w.put[ArchiveScalar[.float64]](value)
        w.put[ArchiveScalar[.float64, Endian.big]](value)
        for j in range(8):
            assert_equal(w.bytes()[j], UInt8(u >> UInt64(j * 8)))
            assert_equal(w.bytes()[15 - j], w.bytes()[j])
        var r = ArchiveReader(w.bytes())
        assert_equal(bitcast[.uint64](r.get[ArchiveScalar[.float64]]()), u)
        assert_equal(
            bitcast[.uint64](r.get[ArchiveScalar[.float64, Endian.big]]()), u
        )


struct Fails(ArchiveCodec):
    comptime Value = UInt8
    comptime min_size = 1

    @staticmethod
    def write(mut w: ArchiveWriter, v: UInt8) raises ArchiveError:
        w.put[ArchiveScalar[.uint8]](v)
        raise ArchiveError.invalid_value

    @staticmethod
    def read(mut r: ArchiveReader[_]) raises ArchiveError -> UInt8:
        _ = r.get[ArchiveScalar[.uint8]]()
        raise ArchiveError.invalid_value


def test_atomic_failures() raises:
    var w = ArchiveWriter(limit=2)
    w.put[ArchiveScalar[.uint8]](42)
    with assert_raises(error=ArchiveError.invalid_value):
        w.put[Fails](9)
    with assert_raises(error=ArchiveError.output_limit):
        w.put[ArchiveScalar[.uint16]](1)
    assert_equal(len(w), 1)
    assert_equal(w.bytes()[0], UInt8(42))
    var r = ArchiveReader(w.bytes())
    with assert_raises(error=ArchiveError.invalid_value):
        _ = r.get[Fails]()
    with assert_raises(error=ArchiveError.truncated):
        _ = r.get[ArchiveScalar[.uint64]]()
    assert_equal(r.position(), 0)
    assert_equal(r.get[ArchiveScalar[.uint8]](), UInt8(42))
    with assert_raises(error=ArchiveError.invalid_limit):
        _ = ArchiveReader(w.bytes(), max_items=-1)
    with assert_raises(error=ArchiveError.invalid_limit):
        _ = ArchiveWriter(limit=-1)


struct Incomplete(ArchiveCodec):
    comptime Value = UInt8
    comptime min_size = 1

    @staticmethod
    def write(mut w: ArchiveWriter, v: UInt8) raises ArchiveError:
        pass

    @staticmethod
    def read(mut r: ArchiveReader[_]) raises ArchiveError -> UInt8:
        return 2


def test_minimum_size_contract() raises:
    var w = ArchiveWriter()
    with assert_raises(error=ArchiveError.invalid_codec):
        w.put[Incomplete](17)
    assert_equal(len(w), 0)
    w.put[ArchiveScalar[.uint8]](7)
    var r = ArchiveReader(w.bytes())
    with assert_raises(error=ArchiveError.invalid_codec):
        _ = r.get[Incomplete]()
    assert_equal(r.position(), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
