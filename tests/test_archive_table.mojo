from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    ArchiveTable,
    ArchiveScalar,
    ArchiveSequence,
    ArchivePair,
    ArchiveReader,
    ArchiveWriter,
    ArchiveError,
)


comptime U = ArchiveScalar[.uint8]
comptime C = ArchiveTable[U, ArchiveSequence[U]]


def test_fields() raises:
    comptime assert C.Value == Dict[UInt8, List[UInt8]]
    var d = C.Value()
    var w = ArchiveWriter()
    w.put[C](d)
    d[9] = [1, 2]
    w.put[C](d)
    var bytes: List[UInt8] = [0, 0, 0, 0, 1, 0, 0, 0, 9, 2, 0, 0, 0, 1, 2]
    assert_equal(w^.finish(), bytes)
    var r = ArchiveReader(bytes, max_items=3)
    assert_equal(len(r.get[C]()), 0)
    var decoded = r.get[C]()
    assert_equal(decoded[9], d[9])
    decoded[9].append(99)
    assert_equal(len(d[9]), 2)
    assert_equal(r.items_left(), 0)


def test_failed() raises:
    var bytes: List[UInt8] = [2, 0, 0, 0, 9, 1, 0, 0, 0, 3, 7, 2, 0, 0, 0, 8, 2]
    var good = ArchiveReader(bytes)
    var d = good.get[C]()
    for cut in range(len(bytes)):
        var w = ArchiveWriter(limit=cut)
        with assert_raises(error=ArchiveError.output_limit):
            w.put[C](d)
        assert_equal(len(w), 0)
        var r = ArchiveReader(ImmSpan(bytes)[:cut], max_items=5)
        with assert_raises(error=ArchiveError.truncated):
            _ = r.get[C]()
        assert_equal(r.position(), 0)
        assert_equal(r.items_left(), 5)
    for n in range(5):
        var r = ArchiveReader(bytes, max_items=n)
        with assert_raises(error=ArchiveError.item_limit):
            _ = r.get[C]()
        assert_equal(r.items_left(), n)
        assert_equal(r.position(), 0)
    bytes[10] = 9
    bytes[11] = 255
    var r = ArchiveReader(bytes, max_items=5)
    with assert_raises(error=ArchiveError.invalid_value):
        _ = r.get[C]()
    assert_equal(r.items_left(), 5)
    assert_equal(r.position(), 0)


def test_item_order() raises:
    comptime K = ArchiveScalar[.uint16]
    comptime Table = ArchiveTable[K, U]
    comptime Rows = ArchiveSequence[ArchivePair[K, U]]
    var d = Dict[UInt16, UInt8]()
    for i in range(1027):
        d[UInt16(i * 83 % 127)] = UInt8(i)
    for i in range(0, 127, 7):
        _ = d.pop(UInt16(i))
    var w = ArchiveWriter()
    w.put[Table](d)
    var r = ArchiveReader(w.bytes())
    var trial = r.copy()
    var rows = r.get[Rows]()
    var count = 0
    for item in d.items():
        assert_equal(rows[count][0], item.key)
        assert_equal(rows[count][1], item.value)
        count += 1
    assert_equal(count, len(rows))
    var got = trial.get[Table]()
    assert_equal(got, d)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
