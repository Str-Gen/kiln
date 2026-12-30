from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises
from archive_model import Blob, BlobCodec
from datastructures import (
    ArchiveTuple,
    ArchivePair,
    ArchiveScalar,
    ArchiveOptional,
    ArchiveWriter,
    ArchiveReader,
    ArchiveError,
)


comptime U = ArchiveScalar[.uint8]


def test_fields() raises:
    comptime Row = ArchiveTuple[U, ArchiveScalar[.int16], U]
    var w = ArchiveWriter()
    w.put[Row]((UInt8(4), Int16(-2), UInt8(7)))
    w.put[ArchiveTuple[U]](Tuple[UInt8](9))
    var bytes: List[UInt8] = [4, 254, 255, 7, 9]
    assert_equal(w^.finish(), bytes)
    assert_equal(Row.min_size, 4)
    var r = ArchiveReader(bytes)
    var got = r.get[Row]()
    assert_equal(got[0], 4)
    assert_equal(got[1], -2)
    assert_equal(got[2], 7)
    assert_equal(r.get[ArchiveTuple[U]]()[0], 9)
    var rw = ArchiveWriter()
    rw.put[ArchiveTuple[U, U]]((UInt8(99), UInt8(1)))
    var rr = ArchiveReader(rw.bytes())
    var pair = rr.get[ArchivePair[U, U]]()
    assert_equal(pair[0], 99)
    assert_equal(pair[1], 1)


def test_partial_move_only() raises:
    comptime C = ArchiveTuple[BlobCodec, U, BlobCodec, ArchiveOptional[U]]
    var bytes: List[UInt8] = [1, 0, 0, 0, 5, 9, 2, 0, 0, 0, 6, 7, 1, 2]
    var row = C.Value(Blob([5]), UInt8(9), Blob([6, 7]), Optional[UInt8](2))
    assert_equal(C.min_size, 10)
    for n in range(len(bytes)):
        var w = ArchiveWriter(limit=n)
        with assert_raises(error=ArchiveError.output_limit):
            w.put[C](row)
        assert_equal(len(w), 0)
        var r = ArchiveReader(ImmSpan(bytes)[:n], max_items=3)
        with assert_raises(error=ArchiveError.truncated):
            _ = r.get[C]()
        assert_equal(r.position(), 0)
        assert_equal(r.items_left(), 3)
    var good = ArchiveReader(bytes, max_items=3)
    var got = good.get[C]()
    assert_equal(got[0].data, row[0].data)
    assert_equal(got[2].data, row[2].data)
    assert_equal(got[3].value(), 2)
    assert_equal(good.items_left(), 0)
    bytes[12] = 9
    var bad = ArchiveReader(bytes, max_items=3)
    with assert_raises(error=ArchiveError.invalid_tag):
        _ = bad.get[C]()
    assert_equal(bad.position(), 0)
    assert_equal(bad.items_left(), 3)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
