from std.collections import Span
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import (
    ByteParserError,
    ByteRange,
    ByteLiteral,
    ByteBetween,
    ByteClass,
    byte_first,
    byte_repeat,
    byte_then,
    parse_search,
    parse_matches,
)


def test_every_start() raises:
    var raw = List[UInt8](length=70, fill=46)
    var rule = byte_then(ByteLiteral("AB"), ByteBetween(48, 57))
    for k in range(65):
        raw[k + 1] = 65
        raw[k + 2] = 66
        raw[k + 3] = 49
        var data = Span(raw)[1:68]
        for i in range(len(data) + 1):
            var r = parse_search(rule, data, i)
            assert_equal(Bool(r), i <= k)
            if r:
                assert_equal(r.value(), ByteRange(k, k + 3))
        raw[k + 1] = 46
        raw[k + 2] = 46
        raw[k + 3] = 46


def test_empty_and_invalid_start() raises:
    var empty = ByteLiteral("")
    var r = parse_matches(empty, "abc")
    assert_equal(len(r), 4)
    for i in range(4):
        assert_equal(r[i], ByteRange(i, i))
    assert_equal(parse_search(empty, "", 0).value(), ByteRange(0, 0))
    assert_false(parse_search(ByteClass("a"), ""))
    assert_equal(parse_search(ByteLiteral("x"), "éx").value().start, 2)
    for start in [-1, 4, Int.max]:
        with assert_raises[ByteParserError]():
            _ = parse_matches(empty, "abc", start)
        with assert_raises[ByteParserError]():
            _ = parse_search(empty, "abc", start)


def test_order_overlap_and_progress() raises:
    var p = byte_first(ByteLiteral("ab"), ByteLiteral("abc"))
    var got = parse_matches(p, "abcabc")
    assert_equal(got[0], ByteRange(0, 2))
    assert_equal(got[1], ByteRange(3, 5))
    assert_equal(len(parse_matches(ByteLiteral("aa"), "aaaaa")), 2)
    var greedy = byte_repeat(ByteLiteral("x"))
    var mixed = parse_matches(greedy, "xxZx")
    assert_equal(len(mixed), 4)
    assert_equal(mixed[0], ByteRange(0, 2))
    assert_equal(mixed[1], ByteRange(2, 2))
    assert_equal(mixed[2], ByteRange(3, 4))
    assert_equal(mixed[3], ByteRange(4, 4))
    assert_true(parse_search(ByteClass("9"), "X99", 2))


def _run_cases[width: Int]() raises:
    for bound in [0, 1, 2, 4, 5, 8, 15, 32, 63, 64, 65, 257]:
        var set = byte_repeat[width](
            ByteClass("37"), minimum=bound, maximum=bound + 2
        )
        var range_rule = byte_repeat[width](
            ByteBetween(48, 57), minimum=bound, maximum=bound + 2
        )
        var bytes = List[UInt8](length=520, fill=46)
        for i in range(1, 519):
            if i % 103 < 95 and i % 47:
                bytes[i] = 51 if i % 2 else 55
        var data = Span(bytes)[1:519]
        for start in range(0, len(data) + 1, 13):
            var want_start = -1
            var end = 0
            for i in range(start, len(data) + 1):
                var j = i
                while j < len(data) and j - i < bound + 2 and data[j] != 46:
                    j += 1
                if j - i >= bound:
                    want_start = i
                    end = j
                    break
            var a = parse_search(set, data, start)
            var b = parse_search(range_rule, data, start)
            assert_equal(Bool(a), want_start >= 0)
            assert_equal(Bool(b), want_start >= 0)
            if want_start >= 0:
                assert_equal(a.value(), ByteRange(want_start, end))
                assert_equal(b.value(), ByteRange(want_start, end))


def test_run_scan_skips_only_proven_failures() raises:
    _run_cases[1]()
    _run_cases[8]()
    _run_cases[16]()
    _run_cases[32]()
    _run_cases[64]()
    var huge = byte_repeat(ByteClass("a"), minimum=65537)
    assert_false(parse_search(huge, "a" * 65536 + "!"))
    var hit = parse_search(huge, "aa!" + "a" * 65538).value()
    assert_equal(hit, ByteRange(3, 65541))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
