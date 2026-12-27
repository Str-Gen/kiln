from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import ByteRegex, replace_bytes
from regex_model import patterns, word, greedy


def test_compare_every_replacement() raises:
    var cases = patterns()
    var add: List[UInt8] = [0, 36, 49, 92, 255]
    for m in range(len(cases)):
        var expr = ByteRegex(cases[m])
        for k in range(364):
            var raw = word(k)
            var x = ImmSpan(raw)[1:]
            var hits = greedy(m, x, 0)
            for once in [True, False]:
                var expected = List[UInt8]()
                var end = 0
                for hit in hits:
                    expected.extend(x[end : hit.start])
                    expected.extend(ImmSpan(add))
                    end = hit.stop
                    if once:
                        break
                expected.extend(x[end:])
                assert_equal(
                    expr.replace(x, add, first_only=once, limit=len(expected)),
                    expected,
                )
                if len(expected) > 0:
                    with assert_raises():
                        _ = expr.replace(
                            x, add, first_only=once, limit=len(expected) - 1
                        )


def test_alias_deletion_and_limit() raises:
    var data: List[UInt8] = [0, 1, 1, 2, 1, 3]
    var rx = ByteRegex("\\x01+")
    var v = ImmSpan(data)
    var expected: List[UInt8] = [0, 0, 1, 2, 0, 1, 3]
    var result = rx.replace(v, v[:2])
    var delete = rx.replace(v, v[:0])
    var want: List[UInt8] = [0, 2, 3]
    assert_equal(delete, want)
    assert_equal(len(ByteRegex(".*").replace(v, v[:0], limit=0)), 0)
    with assert_raises():
        _ = rx.replace(v[:0], v, limit=-1)
    data.clear()
    assert_equal(result, expected)


def test_literal_replacements() raises:
    var row = StringSpan("aaaaaaaabcababa")
    for p in [String("a"), "aa", "aba", "missing"]:
        var rx = ByteRegex(p)
        for new in [String(""), "abc", "a", "$$1"]:
            var input = row.as_bytes()
            var value = new.as_bytes()
            assert_equal(
                rx.replace(input, value),
                replace_bytes(input, p.as_bytes(), value),
            )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
