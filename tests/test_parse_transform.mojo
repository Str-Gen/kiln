from std.collections import Span
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    ByteRange,
    ByteLiteral,
    ByteBetween,
    byte_repeat,
    parse_transform,
)


def test_callback_order_and_ranges() raises:
    var p = byte_repeat(ByteBetween(48, 57), minimum=1)
    var seen = List[ByteRange]()

    def size(hit: ByteRange) raises {mut seen} -> List[UInt8]:
        seen.append(hit)
        return [UInt8(48 + len(hit))]

    var output = parse_transform(p, "12a345b6", size)
    assert_equal(String(from_utf8=Span(output)), "2a3b1")
    assert_equal(len(seen), 3)
    assert_equal(seen[0], ByteRange(0, 2))
    assert_equal(seen[1], ByteRange(3, 6))
    assert_equal(seen[2], ByteRange(7, 8))
    output = parse_transform(p, "abc".as_bytes(), size)
    assert_equal(String(from_utf8=Span(output)), "abc")
    assert_equal(len(seen), 3)
    output = parse_transform(p, "4xx8", size, first_only=True)
    assert_equal(len(seen), 4)
    assert_equal(String(from_utf8=Span(output)), "1xx8")


def test_empty_progress_and_failure() raises:
    var count = 0

    def replace_one(hit: ByteRange) raises {mut count} -> List[UInt8]:
        count += 1
        if count == 3:
            raise Error("requested stop")
        return [UInt8(hit.start)]

    var p = ByteLiteral("")
    with assert_raises():
        _ = parse_transform(p, "abcde", replace_one, limit=-1)
    assert_equal(count, 0)
    with assert_raises(contains="requested stop"):
        _ = parse_transform(p, "abcde", replace_one)
    assert_equal(count, 3)
    count = 0
    with assert_raises():
        _ = parse_transform(p, "abc", replace_one, limit=1)
    assert_equal(count, 1)
    count = 0
    var raw = parse_transform(p, "", replace_one, limit=1)
    assert_equal(len(raw), 1)
    assert_equal(count, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
