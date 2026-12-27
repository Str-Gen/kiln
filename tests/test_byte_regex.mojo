from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import ByteRegex, RegexError


def bad(expr: StringSpan, expected: RegexError) raises:
    try:
        _ = ByteRegex(expr)
    except err:
        assert_equal(err, expected)
        return
    assert_true(False)


def test_errors_point_into_original_bytes() raises:
    bad("(", RegexError.group(0))
    bad("((x)", RegexError.group(0))
    bad("()", RegexError.empty_branch(1))
    bad("a|", RegexError.empty_branch(1))
    bad("a||b", RegexError.empty_branch(2))
    bad("a(|b)", RegexError.empty_branch(2))
    bad("π)", RegexError.group(2))
    bad("(a|)", RegexError.empty_branch(3))
    bad("*", RegexError.quantifier(0))
    bad("a+?", RegexError.quantifier(2))
    bad("^*", RegexError.quantifier(1))
    bad("a\\", RegexError.escape(1))
    bad("x\\1", RegexError.escape(1))
    bad("a\\x2", RegexError.escape(1))
    bad("a\\xx0", RegexError.escape(1))
    bad("a{1,2}", RegexError.unsupported(1))
    bad("(?=ab)", RegexError.quantifier(1))
    bad("[]", RegexError.bad_class(0))
    bad("[^]", RegexError.bad_class(0))
    bad("[a", RegexError.bad_class(0))
    bad("[c-a]", RegexError.bad_range(2))
    bad("[a-\\d]", RegexError.bad_range(2))
    bad("a[[:alpha:]]", RegexError.unsupported(2))


def test_classes_and_escapes_all_bytes() raises:
    var exprs: List[String] = [
        ".",
        "\\s",
        "\\d",
        "\\w",
        "\\S",
        "\\D",
        "\\W",
        "[^\\d_-]",
        "[-a-c]",
        "[a-c-]",
        "[\\x00-\\xFF]",
        "[\\]\\-\\\\]",
        "[\\n\\r\\f\\t\\v]",
    ]
    for k in range(len(exprs)):
        var rx = ByteRegex(exprs[k])
        for i in range(256):
            var data: List[UInt8] = [UInt8(i)]
            var digit = 48 <= i <= 57
            var space = i == 32 or 9 <= i <= 13
            var word = digit or 65 <= i <= 90 or 97 <= i <= 122 or i == 95
            var edge = i == 45 or 97 <= i <= 99
            var expected: List[Bool] = [
                True,
                space,
                digit,
                word,
                not space,
                not digit,
                not word,
                not digit and i != 95 and i != 45,
                edge,
                edge,
                True,
                i == 93 or i == 45 or i == 92,
                9 <= i <= 13,
            ]
            assert_equal(rx.full_match(data), expected[k])


def test_owns_pattern_and_uses_no_recursive_stack() raises:
    var raw: List[UInt8] = [0, 255, 43]
    var rx = ByteRegex(ImmSpan(raw)[1:])
    raw.clear()
    var twin = rx.copy()
    var input: List[UInt8] = [255, 255]
    assert_true(rx.full_match(input))
    assert_true(twin.full_match(input))
    var depth = 8192
    var pattern = List[UInt8](length=depth, fill=40)
    pattern.append(97)
    for _ in range(depth):
        pattern.append(41)
        pattern.append(63)
    var nested = ByteRegex(pattern)
    assert_true(nested.full_match(""))
    assert_true(nested.full_match("a"))
    assert_true(not nested.full_match("aa"))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
