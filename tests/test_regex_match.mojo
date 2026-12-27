from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import ByteRegex
from regex_model import patterns, word, accepts


def test_small_languages() raises:
    var cases = patterns()
    for m in range(len(cases)):
        var expr = ByteRegex(cases[m])
        for k in range(1093):
            var raw = word(k)
            var x = ImmSpan(raw)[1:]
            assert_equal(expr.full_match(x), accepts(m, x, 0, len(x)))


def test_ambiguous_loops_are_bounded() raises:
    var raw = List[UInt8](length=50000, fill=97)
    var expr = ByteRegex("^((a|aa|aaa)*|a?)*b$")
    assert_true(not expr.full_match(raw))
    raw[0] = 98
    assert_true(not expr.full_match(raw))
    raw[0] = 97
    raw.append(98)
    assert_true(expr.full_match(raw))
    raw.append(10)
    assert_true(not expr.full_match(raw))


def test_literal_and_empty_semantics() raises:
    var expr = ByteRegex("a\\.b\\?\\+\\(\\)\\[\\]\\^\\$\\{\\}\\|\\*")
    assert_true(expr.full_match("a.b?+()[]^${}|*"))
    assert_true(ByteRegex("^$").full_match(""))
    assert_true(not ByteRegex("^$").full_match("\n"))
    assert_true(ByteRegex("a.b").full_match("a\nb"))
    assert_true(ByteRegex("..").full_match("π"))
    assert_true(not ByteRegex(".").full_match("π"))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
