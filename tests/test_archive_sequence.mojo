from std.testing import TestSuite, assert_equal, assert_raises
from std.sys import Endian
from datastructures import (
    ArchiveWriter,
    ArchiveReader,
    ArchiveSequence,
    ArchiveScalar,
    ArchiveRecord,
    ArchiveIntegers,
    ArchiveError,
    ArchiveCodec,
)


def test_nested_remaining_budget() raises:
    comptime Rows = ArchiveSequence[ArchiveSequence[ArchiveScalar[.int32]]]
    var rows: List[List[Int32]] = [[1, 2], [], [3, 4, 5]]
    var w = ArchiveWriter()
    w.put[Rows](rows)
    w.put[Rows](rows)
    var r = ArchiveReader(w.bytes(), max_items=15)
    assert_equal(r.get[Rows](), rows)
    assert_equal(r.items_left(), 7)
    var at = r.position()
    with assert_raises(error=ArchiveError.item_limit):
        _ = r.get[Rows]()
    assert_equal(r.items_left(), 7)
    assert_equal(r.position(), at)
    var other = ArchiveReader(w.bytes(), max_items=16)
    _ = other.get[Rows]()
    assert_equal(other.get[Rows](), rows)
    assert_equal(other.items_left(), 0)


def test_vector_and_scalar_wire_equality() raises:
    comptime for j in range(5):
        comptime width = 1 << j
        comptime Simple = ArchiveSequence[ArchiveScalar[.int32, Endian.big]]
        comptime Bulk = ArchiveIntegers[.int32, Endian.big, width]
        for n in [0, 1, 2, 7, 8, 15, 16, 19, 33, 513]:
            var values = List[Int32](capacity=n)
            for i in range(n):
                values.append(Int32(i * 719 - 473))
            var w = ArchiveWriter()
            w.put[ArchiveScalar[.uint8]](77)
            w.put[Simple](values)
            var k = len(w) - 1
            w.put[Bulk](values)
            assert_equal(k, 4 + n * 4)
            for i in range(k):
                assert_equal(w.bytes()[1 + i], w.bytes()[1 + k + i])
            var r = ArchiveReader(w.bytes()[1:])
            assert_equal(r.get[Bulk](), values)
            assert_equal(r.get[Simple](), values)
            assert_equal(r.remaining(), 0)


def test_untrusted_size_and_frame_rollback() raises:
    var hostile: List[UInt8] = [255, 255, 255, 255]
    var r = ArchiveReader(hostile)
    with assert_raises(error=ArchiveError.item_limit):
        _ = r.get[ArchiveSequence[ArchiveScalar[.int16]]]()
    assert_equal(r.position(), 0)
    var uncapped = ArchiveReader(hostile, max_items=Int.max)
    with assert_raises(error=ArchiveError.truncated):
        _ = uncapped.get[ArchiveIntegers[.uint64]]()
    assert_equal(uncapped.position(), 0)
    var values: List[UInt16] = [1, 2, 3, 4]
    comptime Message = ArchiveRecord[ArchiveSequence[ArchiveScalar[.uint16]], 7]
    var w = ArchiveWriter()
    w.put[Message](values)
    var bytes = w^.finish()
    bytes[10] = 3
    var u = ArchiveReader(bytes, max_items=4)
    with assert_raises(error=ArchiveError.trailing_bytes):
        _ = u.get[Message]()
    assert_equal(u.position(), 0)
    assert_equal(u.items_left(), 4)


@fieldwise_init
struct Packet(Movable):
    var payload: List[UInt8]


struct PacketCodec(ArchiveCodec):
    comptime Value = Packet
    comptime min_size = 4

    @staticmethod
    def write(mut w: ArchiveWriter, p: Packet) raises ArchiveError:
        w.put[ArchiveSequence[ArchiveScalar[.uint8]]](p.payload)

    @staticmethod
    def read(mut r: ArchiveReader[_]) raises ArchiveError -> Packet:
        return Packet(r.get[ArchiveSequence[ArchiveScalar[.uint8]]]())


def test_move_only_prefix_cleanup() raises:
    comptime Packets = ArchiveSequence[PacketCodec]
    var p = List[Packet]()
    for i in range(4):
        p.append(Packet(List[UInt8](length=i + 1, fill=UInt8(10 + i))))
    var w = ArchiveWriter()
    w.put[Packets](p)
    for n in range(len(w)):
        var short = ArchiveReader(w.bytes()[:n])
        with assert_raises(error=ArchiveError.truncated):
            _ = short.get[Packets]()
        assert_equal(short.position(), 0)
    var r = ArchiveReader(w.bytes())
    var loaded = r.get[Packets]()
    for i in range(4):
        assert_equal(loaded[i].payload, p[i].payload)


def test_bounded_sequence_encoding() raises:
    comptime Nested = ArchiveSequence[ArchiveSequence[ArchiveScalar[.int32]]]
    var rows: List[List[Int32]] = [[1], [], [2, 3], [4, 5, 6]]
    var expected = ArchiveWriter()
    expected.put[Nested](rows)
    for n in range(len(expected)):
        var w = ArchiveWriter(limit=n + 1)
        w.put[ArchiveScalar[.int8]](7)
        with assert_raises(error=ArchiveError.output_limit):
            w.put[Nested](rows)
        assert_equal(len(w), 1)
        assert_equal(w.bytes()[0], UInt8(7))
    var exact = ArchiveWriter(limit=len(expected))
    exact.put[Nested](rows)
    assert_equal(exact^.finish(), expected^.finish())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
