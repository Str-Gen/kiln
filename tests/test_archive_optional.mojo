from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_false,
    assert_true,
)
from datastructures import (
    ArchiveWriter,
    ArchiveReader,
    ArchiveSequence,
    ArchiveScalar,
    ArchiveOptional,
    ArchiveError,
)


def test_presence_tags_and_zero() raises:
    comptime Field = ArchiveOptional[ArchiveScalar[.int16]]
    var w = ArchiveWriter()
    w.put[Field](None)
    w.put[Field](Optional[Int16](0))
    w.put[Field](Optional[Int16](-3))
    var bytes = w^.finish()
    var expected: List[UInt8] = [0, 1, 0, 0, 1, 253, 255]
    assert_equal(bytes, expected)
    var r = ArchiveReader(bytes)
    assert_false(Bool(r.get[Field]()))
    assert_equal(r.get[Field]().value(), Int16(0))
    assert_equal(r.get[Field]().value(), Int16(-3))
    assert_equal(r.remaining(), 0)


def test_invalid_discriminator_and_partial_value() raises:
    comptime Field = ArchiveOptional[ArchiveScalar[.uint16]]
    for tag in range(2, 256):
        var bytes: List[UInt8] = [UInt8(tag), 0, 1, 2]
        var r = ArchiveReader(bytes)
        with assert_raises(error=ArchiveError.invalid_tag):
            _ = r.get[Field]()
        assert_equal(r.position(), 0)
    var absent: List[UInt8] = [1, 0]
    var short = ArchiveReader(absent)
    with assert_raises(error=ArchiveError.truncated):
        _ = short.get[Field]()
    assert_equal(short.position(), 0)
    var w = ArchiveWriter(limit=2)
    with assert_raises(error=ArchiveError.output_limit):
        w.put[Field](Optional[UInt16](44))
    assert_equal(len(w), 0)


def test_nested_optional_collections() raises:
    comptime Field = ArchiveOptional[
        ArchiveSequence[ArchiveOptional[ArchiveScalar[.uint8]]]
    ]
    var some: List[Optional[UInt8]] = []
    some.append(None)
    some.append(Optional[UInt8](8))
    var w = ArchiveWriter()
    w.put[Field](Optional[List[Optional[UInt8]]](List[Optional[UInt8]]()))
    w.put[Field](Optional[List[Optional[UInt8]]](some^))
    var r = ArchiveReader(w.bytes())
    var empty = r.get[Field]()
    assert_true(Bool(empty))
    assert_equal(len(empty.value()), 0)
    var values = r.get[Field]()
    assert_false(Bool(values.value()[0]))
    assert_equal(values.value()[1].value(), UInt8(8))
    assert_equal(r.remaining(), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
