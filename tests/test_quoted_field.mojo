from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import quote_field, unquote_field, FormatError


def test_exact_quotes() raises:
    assert_equal(quote_field(""), '""')
    assert_equal(quote_field('a"b\\c'), '"a\\"b\\\\c"')
    assert_equal(quote_field("ab'c!", delimiter="'", escape="!"), "'ab!'c!!'")
    for s in [
        "",
        "a",
        "a\x00b",
        "é λ 💡",
        "a,b|c;d\n",
        "\"\\'!!",
        "\t   ",
        "a" * 3000,
    ]:
        assert_equal(unquote_field(quote_field(s)), s)
        var encoded = quote_field(s, delimiter="'", escape="!")
        assert_equal(unquote_field(encoded, delimiter="'", escape="!"), s)


def test_bad_delimiters_and_suffixes() raises:
    for s in ["", "'", "ab", '"ab', '"a\\', '"a\\q"', '"b"x', '"x" ', '"""']:
        with assert_raises[FormatError]():
            _ = unquote_field(s)
    for marker in ["", "ab", "é", "\\"]:
        with assert_raises[FormatError]():
            _ = quote_field("ok", delimiter=marker)
        with assert_raises[FormatError]():
            _ = unquote_field("ok", delimiter=marker)


def test_escaped_groups_and_offset_subspans() raises:
    for size in range(133):
        var value = String("!") + "x" * size + "'λ!''" + "aa!" * size
        var piece = StringSpan(value)[byte=1:]
        var expected = quote_field[1](piece, delimiter="'", escape="!")
        assert_equal(
            unquote_field(expected, delimiter="'", escape="!"), String(piece)
        )
        comptime for w in [8, 16, 32, 64]:
            assert_equal(
                quote_field[w](piece, delimiter="'", escape="!"), expected
            )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
