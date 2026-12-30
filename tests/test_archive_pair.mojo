from std.collections import ImmSpan
from std.sys import Endian
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    ArchiveWriter,
    ArchiveReader,
    ArchivePair,
    ArchiveCodec,
    ArchiveScalar,
    ArchiveSequence,
    ArchiveError,
)


comptime U = ArchiveScalar[.uint8]


def test_fields() raises:
    comptime P = ArchivePair[
        ArchiveScalar[.int16, Endian.big], ArchiveScalar[.uint32]
    ]
    var w = ArchiveWriter()
    w.put[P]((Int16(-9), UInt32(0x10203040)))
    var expected: List[UInt8] = [255, 247, 64, 48, 32, 16]
    assert_equal(P.min_size, 6)
    assert_equal(w^.finish(), expected)
    var r = ArchiveReader(expected, max_items=0)
    var row = r.get[P]()
    assert_equal(row[0], -9)
    assert_equal(row[1], 0x10203040)
    assert_equal(r.remaining(), 0)


@fieldwise_init
struct _Blob(Movable):
    var data: List[UInt8]


struct _Codec(ArchiveCodec):
    comptime Value = _Blob
    comptime min_size = 4

    @staticmethod
    def write(mut w: ArchiveWriter, value: _Blob) raises ArchiveError:
        w.put[ArchiveSequence[U]](value.data)

    @staticmethod
    def read(mut r: ArchiveReader[_]) raises ArchiveError -> _Blob:
        return _Blob(r.get[ArchiveSequence[U]]())


def test_nested_rollback() raises:
    comptime P = ArchivePair[_Codec, _Codec]
    var pair = P.Value(_Blob([1, 2]), _Blob([3, 4, 5]))
    var bytes: List[UInt8] = [99, 2, 0, 0, 0, 1, 2, 3, 0, 0, 0, 3, 4, 5]
    for cut in range(1, len(bytes)):
        var w = ArchiveWriter(limit=cut)
        w.put[U](99)
        with assert_raises(error=ArchiveError.output_limit):
            w.put[P](pair)
        assert_equal(len(w), 1)
        assert_equal(w.bytes()[0], 99)
        var r = ArchiveReader(ImmSpan(bytes)[:cut], max_items=5)
        _ = r.get[U]()
        with assert_raises(error=ArchiveError.truncated):
            _ = r.get[P]()
        assert_equal(r.position(), 1)
        assert_equal(r.items_left(), 5)
    var too_few = ArchiveReader(bytes, max_items=4)
    _ = too_few.get[U]()
    with assert_raises(error=ArchiveError.item_limit):
        _ = too_few.get[P]()
    assert_equal(too_few.items_left(), 4)
    assert_equal(too_few.position(), 1)
    var ok = ArchiveReader(bytes, max_items=5)
    _ = ok.get[U]()
    var got = ok.get[P]()
    assert_equal(got[0].data, pair[0].data)
    assert_equal(got[1].data, pair[1].data)
    assert_equal(ok.items_left(), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
