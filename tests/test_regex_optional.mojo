"""Optional participation resets between disjoint hits, including empty ones."""
from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import ByteRegex, ByteRange, RegexMatch
from regex_model import patterns, word, greedy


def _check(hit: RegexMatch, data: ImmSpan[UInt8, _], pos: Int) raises -> Int:
    var i = pos + 1
    var b = i < len(data) and data[i] == 98
    var group = hit.group(1)
    assert_equal(Bool(group), b)
    if b:
        assert_equal(group.value(), ByteRange(i, i + 1))
        i += 1
    var j = i
    while j < len(data) and data[j] == 99:
        j += 1
    assert_equal(hit.group(2).value(), ByteRange(i, j))
    assert_equal(hit.whole(), ByteRange(pos, j))
    return j


def test_exhaustive_missing_or_empty() raises:
    var rx = ByteRegex("a(b)?(c*)")
    for k in range(1093):
        var raw = word(k)
        var data = ImmSpan(raw)[1:]
        var text = String(unsafe_from_utf8=data)
        for start in range(len(data) + 1):
            var first = rx.capture_first(text, start)
            var found = rx.capture_all(data, start)
            var i = start
            var count = 0
            while i < len(data):
                var p = text.find("a", i)
                if not p:
                    break
                if count == 0:
                    _ = _check(first.value(), data, p.value())
                assert_true(count < len(found))
                i = _check(found[count], data, p.value())
                count += 1
            assert_equal(Bool(first), count > 0)
            assert_equal(len(found), count)


def test_all_language_boundaries() raises:
    var exprs = patterns()
    for i in range(len(exprs)):
        var rx = ByteRegex(exprs[i])
        for k in range(121):
            var raw = word(k)
            var data = ImmSpan(raw)[1:]
            for pos in range(len(data) + 1):
                var want = greedy(i, data, pos)
                var actual = rx.capture_all(data, pos)
                assert_equal(len(actual), len(want))
                for j in range(len(want)):
                    assert_equal(actual[j].whole(), want[j])
                    assert_equal(actual[j].group(0).value(), want[j])
                    for g in range(1, rx.group_count() + 1):
                        var part = actual[j].group(g)
                        if part:
                            assert_true(
                                want[j].start
                                <= part.value().start
                                <= part.value().stop
                                <= want[j].stop
                            )


def test_anchors_and_fresh_groups() raises:
    var rx = ByteRegex("(^a)|(b$)|(a)")
    var results = rx.capture_all("aaab")
    assert_equal(len(results), 4)
    for i in range(4):
        for g in range(1, 4):
            var want = 1 if i == 0 else (2 if i == 3 else 3)
            assert_equal(Bool(results[i].group(g)), want == g)
    var hit = rx.capture_first("aaab", 1)
    assert_true(not hit.value().group(1))
    assert_equal(hit.value().group(3).value(), ByteRange(1, 2))
    var empty = ByteRegex("(a)?(b*)")
    for start in [Int.min, -1, 5, Int.max]:
        assert_true(not empty.capture_first("aaab", start))
        assert_equal(len(empty.capture_all("aaab", start)), 0)
    var last = empty.capture_first("aaab", 4)
    assert_true(not last.value().group(1))
    assert_equal(last.value().group(2).value(), ByteRange(4, 4))
    var all = empty.capture_all("")
    assert_equal(len(all), 1)
    assert_true(not all[0].group(1))
    assert_equal(all[0].group(2).value(), ByteRange(0, 0))


def test_longest_and_detached_hits() raises:
    var data: List[UInt8] = [97, 98, 97, 98, 0, 97]
    var rx = ByteRegex("(a)|(ab)")
    var hits = rx.capture_all(data)
    data.clear()
    assert_equal(len(hits), 3)
    assert_equal(hits[0].group(2).value(), ByteRange(0, 2))
    assert_equal(hits[1].group(2).value(), ByteRange(2, 4))
    assert_true(not hits[2].group(2))
    assert_equal(hits[2].group(1).value(), ByteRange(5, 6))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
