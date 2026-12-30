from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import ByteRegex, ByteRange
from regex_model import patterns, word, greedy


def test_brute_force_each_start() raises:
    var cases = patterns()
    for m in range(len(cases)):
        var expr = ByteRegex(cases[m])
        for k in range(364):
            var raw = word(k)
            var x = ImmSpan(raw)[1:]
            for pos in range(len(x) + 1):
                var want = greedy(m, x, pos)
                assert_equal(expr.find_all(x, pos), want)
                var first = expr.find_first(x, pos)
                assert_equal(Bool(first), len(want) > 0)
                if first:
                    assert_equal(first.value(), want[0])


def test_late_failure_disjoint_and_empty_matches() raises:
    var raw = List[UInt8](length=25000, fill=97)
    var expr = ByteRegex("a|a*b")
    var hits = expr.find_all(raw)
    assert_equal(len(hits), len(raw))
    raw.append(98)
    assert_equal(expr.find_first(raw).value(), ByteRange(0, len(raw)))
    var empty = ByteRegex("a*")
    var expected: List[ByteRange] = [
        ByteRange(0, 0),
        ByteRange(1, 3),
        ByteRange(4, 4),
    ]
    assert_equal(empty.find_all("baab"), expected)
    for pos in [-1, Int.min, 5, Int.max]:
        assert_true(not empty.find_first("baab", pos))
        assert_equal(len(empty.find_all("baab", pos)), 0)


def test_stdlib_find_and_absolute_anchors() raises:
    var text = StringSpan("cab::abc::abc::")
    var p = StringSpan("abc")
    var expr = ByteRegex(p)
    for i in range(len(text.as_bytes()) + 1):
        var pos = text.find(p, i)
        var span = expr.find_first(text, i)
        assert_equal(Bool(pos), Bool(span))
        if pos:
            assert_equal(span.value(), ByteRange(pos.value(), pos.value() + 3))
    assert_true(not ByteRegex("^abc").find_first(text, 5))
    assert_true(not ByteRegex("abc$").find_first("abc\n"))
    assert_equal(
        ByteRegex("a|ab|abc").find_first("abc").value(), ByteRange(0, 3)
    )
    assert_equal(
        ByteRegex("a*b|a").find_first("aaaab").value(), ByteRange(0, 5)
    )


def test_required_bytes_across_choices_and_tails() raises:
    var expr = ByteRegex("([a-z]+#|[0-9]+#)z?")
    var any = ByteRegex("(#|z)*x?")
    var alternative = ByteRegex("a+|b+")
    var label = ByteRegex("aa")
    var raw = List[UInt8](length=301, fill=97)
    for n in range(1, 270):
        raw[n + 1] = 35
        var data = ImmSpan(raw)[1 : n + 2]
        assert_equal(expr.find_first(data).value(), ByteRange(0, n + 1))
        assert_true(not expr.find_first(data, n))
        assert_true(not expr.find_first(data[:n]))
        assert_equal(any.find_first(data).value(), ByteRange(0, 0))
        assert_equal(alternative.find_first(data).value(), ByteRange(0, n))
        for start in [0, 1, n]:
            assert_equal(len(label.find_all(data, start)), (n - start) // 2)
        raw[n + 1] = 97
    assert_true(alternative.full_match("bbb"))
    assert_true(any.full_match("x"))


def test_sparse_scan_frontiers() raises:
    # Every skew and tail around four native byte lanes, in both directions.
    var rx = ByteRegex("a(b)?(c*)")
    var rev = ByteRegex("(c*)(b)?a")
    var x = List[UInt8](length=520, fill=120)
    for n in range(1, 270):
        for i in range(len(x)):
            x[i] = UInt8(120 + i % 6)
        var k = n % 64
        x[k + n] = 97
        x[k + n + 1] = 98
        x[k + n + 2] = 99
        x[k + n + 3] = 99
        x[k + n + 4] = 97
        var data = ImmSpan(x)[k : k + n + 136]
        for offset in [0, n - 1, n]:
            var a = ByteRange(n, n + 4)
            var b = ByteRange(n + 4, n + 5)
            assert_equal(rx.find_all(data, offset), [a, b])
            assert_equal(rx.find_first(data, offset).value(), a)
            assert_equal(
                rev.find_all(data, offset),
                [ByteRange(n, n + 1), ByteRange(n + 2, n + 5)],
            )
        assert_equal(
            rx.find_first(data, n + 1).value(), ByteRange(n + 4, n + 5)
        )
        assert_equal(rx.find_all(data, n + 1), [ByteRange(n + 4, n + 5)])
        assert_equal(len(rx.find_all(data, n + 5)), 0)


def test_skips_preserve_boundaries() raises:
    var s = String("z") * 137 + "abc" + String("z") * 129 + "d"
    for p in [
        "(^a)|(b$)|(c)",
        "(a|c|d)",
        "(a|b|c|d)",
        "(a?|b?)*",
        "(a?)*c",
        "[cd]",
        "^|$",
    ]:
        var rx = ByteRegex(p)
        var expect = List[ByteRange]()
        var data = s.as_bytes()
        for i in range(len(data) + 1):
            # For these inputs compare with a direct full-match model on
            # individual substrings, taking absolute anchors separately.
            if p == "(^a)|(b$)|(c)":
                if i == 139:
                    expect.append(ByteRange(i, i + 1))
            elif p == "^|$":
                if i == 0 or i == len(data):
                    expect.append(ByteRange(i, i))
            elif p == "(a?|b?)*":
                if i == 137:
                    expect.append(ByteRange(i, i + 2))
                elif i != 138 and i != 139:
                    expect.append(ByteRange(i, i))
            elif i < len(data) and rx.full_match(data[i : i + 1]):
                expect.append(ByteRange(i, i + 1))
        assert_equal(rx.find_all(data), expect)
        assert_equal(rx.find_first(data).value(), expect[0])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
