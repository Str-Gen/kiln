"""ASCII equivalence classes leave all source bytes intact."""

from std.collections import ImmSpan
from std.testing import (
    TestSuite,
    assert_true,
    assert_false,
    assert_equal,
    assert_raises,
)
from datastructures import ByteRegex, ByteRange, RegexError


def test_every_pair() raises:
    var digits = String("0123456789abcdef")
    var d = digits.as_bytes()
    var folded = List[Int]()
    for i in range(256):
        folded.append(i + 32 if 65 <= i <= 90 else i)
    for i in range(256):
        var pattern: List[UInt8] = [92, 120, d[i // 16], d[i % 16]]
        var expr = ByteRegex(pattern, ignore_case=True)
        pattern.clear()
        var buf: List[UInt8] = [0]
        for j in range(256):
            buf[0] = UInt8(j)
            assert_equal(expr.full_match(buf), folded[i] == folded[j])


def test_range_before_negation() raises:
    for pair in [
        (65, 70),
        (97, 122),
        (90, 97),
        (65, 122),
        (33, 99),
        (113, 113),
        (64, 64),
    ]:
        var low = pair[0]
        var high = pair[1]
        var class_bytes: List[UInt8] = [91, UInt8(low), 45, UInt8(high), 93]
        var accept = ByteRegex(class_bytes, ignore_case=True)
        class_bytes.insert(1, 94)
        var reject = ByteRegex(class_bytes, ignore_case=True)
        for j in range(256):
            var other = j
            if 65 <= j <= 90 or 97 <= j <= 122:
                other = j ^ 32
            var yes = low <= j <= high or low <= other <= high
            var data: List[UInt8] = [UInt8(j)]
            assert_equal(accept.full_match(data), yes)
            assert_equal(reject.full_match(data), not yes)
    with assert_raises(error=RegexError.bad_range(2)):
        _ = ByteRegex("[z-A]", ignore_case=True)
    assert_true(ByteRegex("[^X\\d]+", ignore_case=True).full_match("aF"))
    assert_false(ByteRegex("[^X\\d]+", ignore_case=True).full_match("ax"))


def test_global_captures_case_and_offsets() raises:
    var rx = ByteRegex("(?:FOO|bar)([A-C]+)", ignore_case=True)
    var text = String("fooBcb!BaRA!BARaBcD")
    var spans = rx.capture_all(text)
    assert_equal(len(spans), 3)
    assert_equal(spans[0].group(1).value(), ByteRange(3, 6))
    assert_equal(spans[1].whole(), ByteRange(7, 11))
    var out = rx.replace_groups(text, "$1:$&")
    assert_equal(
        String(unsafe_from_utf8=Span(out)), "Bcb:fooBcb!A:BaRA!aBc:BARaBcD"
    )
    assert_false(ByteRegex("abc").full_match("ABC"))
    assert_true(ByteRegex("aBc", ignore_case=True).full_match("ABC"))
    assert_false(ByteRegex("é", ignore_case=True).full_match("É"))
    assert_true(ByteRegex("πX", ignore_case=True).full_match("πx"))
    assert_true(ByteRegex("", ignore_case=True).full_match(""))
    var complement = ByteRegex("\\D+", ignore_case=True)
    assert_false(complement.full_match("2"))
    assert_true(complement.full_match("D"))


def test_ascii_stdlib_and_unaligned_tails() raises:
    var expr = ByteRegex("AbC", ignore_case=True)
    var copy = expr.copy()
    for n in range(161):
        var text = String("a")
        for _ in range(n):
            text.write("@")
        text.write("aBCxAbCzABC")
        var bytes = ImmSpan(text.as_bytes())[1:]
        var found = copy.find_all(bytes)
        var lowered = String(unsafe_from_utf8=bytes).lower()
        assert_equal(found[0].start, lowered.find("abc").value())
        assert_equal(len(found), 3)
        for i in range(3):
            assert_equal(found[i], ByteRange(n + 4 * i, n + 4 * i + 3))
        assert_equal(copy.find_first(bytes, n + 1).value(), found[1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
