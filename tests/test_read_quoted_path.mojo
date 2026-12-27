from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import read_quoted_path, QuotedPathError


def test_read_and_resume() raises:
    var x = String('\t"a b\\"c\\\\d"after  ""')
    var p = read_quoted_path(x)
    assert_equal(p.text, 'a b"c\\d')
    assert_equal(p.next, 12)
    var q = read_quoted_path(x, p.next)
    assert_equal(q.text, "after")
    var r = read_quoted_path(x, q.next)
    assert_equal(r.text, "")
    assert_equal(r.next, x.byte_length())
    assert_equal(read_quoted_path('"\\z\\é\\😀"').text, "zé😀")
    assert_equal(read_quoted_path('  a\\b"z \t').text, 'a\\b"z')
    assert_equal(read_quoted_path("\u00a0z x").text, "\u00a0z")
    assert_equal(read_quoted_path("\r\n\u000b\u000cABC").next, 7)
    assert_equal(read_quoted_path("é x", 2).text, "x")


def test_positions() raises:
    for k in [-1, 1, 3, Int.max]:
        with assert_raises(error=QuotedPathError.invalid_start(k)):
            _ = read_quoted_path("é", k)
    with assert_raises(error=QuotedPathError.missing_field(2)):
        _ = read_quoted_path(" \n")
    with assert_raises(error=QuotedPathError.missing_field(0)):
        _ = read_quoted_path("")
    with assert_raises(error=QuotedPathError.invalid_escape(4)):
        _ = read_quoted_path(' "é\\')
    with assert_raises(error=QuotedPathError.missing_quote(5)):
        _ = read_quoted_path('"a\\"b')


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
