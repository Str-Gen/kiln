"""Counted fragments preserve original captures and bounded compilation."""

from std.collections import ImmSpan
from std.testing import (
    TestSuite,
    assert_true,
    assert_false,
    assert_raises,
    assert_equal,
)
from datastructures import ByteRegex, ByteRange, RegexError
from regex_model import word


def _ranges(
    data: ImmSpan[UInt8, _], start: Int, minimum: Int, maximum: Int
) -> List[ByteRange]:
    var i = start
    var expected = List[ByteRange]()
    while i <= len(data):
        var j = i
        while j < len(data) and j - i < maximum and data[j] != 99:
            j += 1
        if j - i >= minimum and (
            j != i or not expected or expected[len(expected) - 1].stop != i
        ):
            expected.append(ByteRange(i, j))
            i = j if j > i else i + 1
        else:
            i += 1
    return expected^


def test_finite_and_open_languages() raises:
    for minimum in range(4):
        for maximum in range(minimum, 6):
            var p = String("(?:a|b){", minimum)
            if maximum != minimum:
                p.write(",")
                if maximum != 5:
                    p.write(maximum)
            p.write("}")
            var expr = ByteRegex(p, state_limit=64)
            var upper = Int.max if maximum == 5 else maximum
            for k in range(364):
                var raw = word(k)
                var data = ImmSpan(raw)[1:]
                var valid = (
                    minimum <= len(data) <= upper and UInt8(99) not in data
                )
                assert_equal(expr.full_match(data), valid)
                for start in range(len(data) + 1):
                    var ranges = _ranges(data, start, minimum, upper)
                    assert_equal(expr.find_all(data, start), ranges)
                    var first = expr.find_first(data, start)
                    assert_equal(Bool(first), Bool(ranges))
                    if first:
                        assert_equal(first.value(), ranges[0])


def test_repeated_capture_tags() raises:
    var rx = ByteRegex("((a)|b){2,4}(c){0}", state_limit=100)
    assert_equal(rx.group_count(), 3)
    assert_equal(rx.group_info(1).pattern, ByteRange(0, 7))
    assert_equal(rx.group_info(2).parent, 1)
    var hit = rx.capture_full("abb")
    assert_equal(hit.value().group(1).value(), ByteRange(2, 3))
    assert_equal(hit.value().group(2).value(), ByteRange(0, 1))
    assert_false(hit.value().group(3))
    var out = rx.replace_groups("abbcba", "$2:$1$3")
    assert_equal(String(unsafe_from_utf8=Span(out)), "a:bca:a")
    var literal = ByteRegex("(ab){2}", state_limit=9)
    assert_equal(
        literal.capture_first("xabab").value().group(1).value(), ByteRange(3, 5)
    )
    var optional = ByteRegex("(a?){3}", state_limit=32)
    assert_equal(
        optional.capture_full("a").value().group(1).value(), ByteRange(1, 1)
    )
    # Greedy inner count takes two pairs first, leaving the final pair.
    var nested = ByteRegex("((a_){1,2}){2,3}", state_limit=100)
    var tie = nested.capture_first("a_a_a_")
    assert_equal(tie.value().whole(), ByteRange(0, 6))
    assert_equal(tie.value().group(1).value(), ByteRange(4, 6))
    assert_equal(tie.value().group(2).value(), ByteRange(4, 6))
    var zero = ByteRegex("(abc){0}", state_limit=10)
    assert_false(zero.capture_full("").value().group(1))
    assert_equal(zero.find_all("x"), [ByteRange(0, 0), ByteRange(1, 1)])


def test_nested_forks_and_bytes() raises:
    var expr = ByteRegex(
        "(?:(a|bb){1,2}c){2,3}", ignore_case=True, state_limit=128
    )
    assert_true(expr.full_match("AbbcAc"))
    assert_false(expr.full_match("Abbca"))
    assert_equal(
        expr.find_all("!AbbcAc#bbcac"), [ByteRange(1, 7), ByteRange(8, 13)]
    )
    var unbounded = ByteRegex("(?:ab+){2,}", state_limit=64)
    assert_true(unbounded.full_match("abbababb"))
    assert_false(unbounded.full_match("abbb"))
    var p: List[UInt8] = [0, 123, 48, 50, 125, 255, 123, 49, 44, 125]
    var bytes: List[UInt8] = [0, 0, 255, 255, 255]
    var raw = ByteRegex(p, state_limit=8)
    p.clear()
    assert_true(raw.full_match(bytes))
    assert_true(ByteRegex("[{}]{2}\\{", state_limit=10).full_match("{}{"))


def test_budget_and_bad_counts() raises:
    assert_true(ByteRegex("a{2,4}", state_limit=7).full_match("aaa"))
    assert_true(ByteRegex("(a){3}", state_limit=10).full_match("aaa"))
    assert_true(ByteRegex("", state_limit=1).full_match(""))
    with assert_raises(error=RegexError.too_large()):
        _ = ByteRegex("a{2,4}", state_limit=6)
    with assert_raises(error=RegexError.too_large()):
        _ = ByteRegex("(a){3}", state_limit=9)
    with assert_raises(error=RegexError.too_large()):
        _ = ByteRegex("a|a", state_limit=3)
    with assert_raises(error=RegexError.invalid_limit()):
        _ = ByteRegex("", state_limit=-1)
    for p in [
        "a{999999999999999999999}",
        "(?:a{1000}){100000000}",
        "a{0,9223372036854775807}",
        "a{9223372036854775807,}",
    ]:
        with assert_raises(error=RegexError.too_large()):
            _ = ByteRegex(p, state_limit=2048)
    for p in [
        "a{",
        "a{}",
        "a{,}",
        "a{,2}",
        "a{1",
        "a{2,1}",
        "a{2,,}",
        "a{ 1}",
        "a{-2}",
        "a{1,2x}",
    ]:
        with assert_raises(error=RegexError.bad_count(1)):
            _ = ByteRegex(p, state_limit=128)
    for p in ["a*{3}", "\\b{1}"]:
        with assert_raises(error=RegexError.quantifier(2)):
            _ = ByteRegex(p, state_limit=64)
    with assert_raises(error=RegexError.quantifier(4)):
        _ = ByteRegex("a{1}?", state_limit=8)
    with assert_raises(error=RegexError.quantifier(0)):
        _ = ByteRegex("{2}", state_limit=8)
    with assert_raises(error=RegexError.unsupported(1)):
        _ = ByteRegex("a{1,2}")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
