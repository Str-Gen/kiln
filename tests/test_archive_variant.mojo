from std.collections import ImmSpan
from std.utils.variant import Variant
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from archive_model import Blob, BlobCodec
from datastructures import (
    ArchiveWriter,
    ArchiveReader,
    ArchiveVariant,
    ArchiveScalar,
    ArchiveError,
)


comptime U = ArchiveScalar[.uint8]
comptime C = ArchiveVariant[ArchiveScalar[.int16], U, BlobCodec]


def test_fields() raises:
    comptime assert C.Value == Variant[Int16, UInt8, Blob]
    var w = ArchiveWriter()
    w.put[C](C.Value(Int16(-2)))
    w.put[C](C.Value(UInt8(255)))
    var moved = C.Value(Blob([6, 7]))
    w.put[C](moved)
    var bytes: List[UInt8] = [0, 254, 255, 1, 255, 2, 2, 0, 0, 0, 6, 7]
    assert_equal(C.min_size, 2)
    assert_equal(w^.finish(), bytes)
    assert_true(moved.isa[Blob]())
    var r = ArchiveReader(bytes, max_items=2)
    var a = r.get[C]()
    var b = r.get[C]()
    var c = r.get[C]()
    assert_true(a.isa[Int16]())
    assert_true(b.isa[UInt8]())
    assert_true(c.isa[Blob]())
    assert_equal(a^.unwrap[Int16](), -2)
    assert_equal(b^.unwrap[UInt8](), 255)
    var got = c^.unwrap[Blob]()
    var want = moved^.unwrap[Blob]()
    assert_equal(got.data, want.data)
    assert_equal(r.remaining(), 0)
    assert_equal(r.items_left(), 0)


def test_errors() raises:
    var bytes: List[UInt8] = [2, 2, 0, 0, 0, 99, 42]
    var v = C.Value(Blob([99, 42]))
    for n in range(len(bytes)):
        var w = ArchiveWriter(limit=n)
        with assert_raises(error=ArchiveError.output_limit):
            w.put[C](v)
        assert_equal(len(w), 0)
        var r = ArchiveReader(ImmSpan(bytes)[:n], max_items=2)
        with assert_raises(error=ArchiveError.truncated):
            _ = r.get[C]()
        assert_equal(r.position(), 0)
        assert_equal(r.items_left(), 2)
    for tag in range(3, 256):
        bytes[0] = UInt8(tag)
        var r = ArchiveReader(bytes, max_items=3)
        with assert_raises(error=ArchiveError.invalid_tag):
            _ = r.get[C]()
        assert_equal(r.position(), 0)
        assert_equal(r.items_left(), 3)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
