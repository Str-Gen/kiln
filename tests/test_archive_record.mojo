from std.testing import TestSuite, assert_equal, assert_raises
from std.sys import Endian
from datastructures import (
    ArchiveWriter,
    ArchiveReader,
    ArchiveScalar,
    ArchiveRecord,
    ArchiveError,
    ArchiveCodec,
)


comptime Code = ArchiveRecord[
    ArchiveScalar[.uint16, Endian.big], 0x12345678, 513
]


def test_framing_and_sequence() raises:
    var w = ArchiveWriter()
    w.put[Code](0x3344)
    w.put[Code](1234)
    var expected: List[UInt8] = [120, 86, 52, 18, 1, 2, 2, 0, 0, 0, 51, 68]
    for i in range(len(expected)):
        assert_equal(w.bytes()[i], expected[i])
    var r = ArchiveReader(w.bytes())
    assert_equal(r.get[Code](), UInt16(0x3344))
    assert_equal(r.position(), 12)
    var copy = r.copy()
    assert_equal(r.get[Code](), UInt16(1234))
    assert_equal(r.remaining(), 0)
    assert_equal(copy.position(), 12)
    assert_equal(copy.get[Code](), UInt16(1234))


def test_wrong_type_and_version() raises:
    var w = ArchiveWriter()
    w.put[Code](2)
    var r = ArchiveReader(w.bytes())
    with assert_raises(error=ArchiveError.type_mismatch):
        _ = r.get[ArchiveRecord[ArchiveScalar[.uint16], 123, 513]]()
    with assert_raises(error=ArchiveError.version_mismatch):
        _ = r.get[ArchiveRecord[ArchiveScalar[.uint16], 0x12345678, 1]]()
    assert_equal(r.position(), 0)
    var small = ArchiveReader(w.bytes(), max_payload=1)
    with assert_raises(error=ArchiveError.payload_limit):
        _ = small.get[Code]()
    assert_equal(small.position(), 0)


def test_all_short_inputs_and_bounded_body() raises:
    var w = ArchiveWriter()
    w.put[Code](42)
    for n in range(len(w)):
        var r = ArchiveReader(w.bytes()[:n])
        with assert_raises(error=ArchiveError.truncated):
            _ = r.get[Code]()
        assert_equal(r.position(), 0)
        var dst = ArchiveWriter(limit=n + 1)
        dst.put[ArchiveScalar[.int8]](5)
        with assert_raises(error=ArchiveError.output_limit):
            dst.put[Code](42)
        assert_equal(len(dst), 1)
        assert_equal(dst.bytes()[0], UInt8(5))
    var bytes = w^.finish()
    bytes.append(33)
    bytes[6] = 1
    var small = ArchiveReader(bytes)
    with assert_raises(error=ArchiveError.truncated):
        _ = small.get[Code]()
    assert_equal(small.position(), 0)
    bytes[6] = 3
    var large = ArchiveReader(bytes)
    with assert_raises(error=ArchiveError.trailing_bytes):
        _ = large.get[Code]()
    assert_equal(large.position(), 0)
    for i in range(6, 10):
        bytes[i] = 255
    var over = ArchiveReader(bytes, max_payload=Int.max)
    with assert_raises(error=ArchiveError.truncated):
        _ = over.get[Code]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
