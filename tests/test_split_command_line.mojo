"""Quoted data, adjacent fragments and bounded byte scans."""

from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import CommandQuoting, OptionError, split_command_line


def _check(text: StringSpan, expected: List[String]) raises:
    assert_equal(split_command_line(text), expected)
    comptime for p in range(7):
        assert_equal(split_command_line[1 << p](text), expected)


def test_paired() raises:
    _check("", [])
    _check("  \t\t", [])
    _check(
        "plain\t'one two'\t\"three four\"", ["plain", "one two", "three four"]
    )
    _check("x''y\" z\" '\"' \"'\"", ["xy z", '"', "'"])
    _check(" '' \"\"  x \"\"'' ", ["", "", "x", ""])
    _check(
        "a\\ b x\\\ty '\\n' \\\" \\' \\\\",
        ["a b", "x\ty", "\n", '"', "'", "\\"],
    )
    _check("é\nπ \0\x00 '🦊' $HOME;#()", ["é\nπ", "\0\0", "🦊", "$HOME;#()"])
    _check(" 'a\tb' ab\\ c''d f\\nn ", ["a\tb", "ab cd", "f\nn"])


def test_toggle() raises:
    comptime for p in range(7):
        var got = split_command_line[1 << p, CommandQuoting.toggle](
            "''\t\"\" x'y z\" \"a 'b 'c d"
        )
        var expected: List[String] = ["xy z", "a b", "c d"]
        assert_equal(got, expected)
        var empty = split_command_line[1 << p, CommandQuoting.toggle](" '' \"")
        assert_equal(len(empty), 0)


def test_escaped_round_trip() raises:
    var symbols: List[String] = ["a", " ", "\t", "'", '"', "\\", "\n", "é"]
    var escaped: List[String] = [
        "a",
        "\\ ",
        "\\\t",
        "\\'",
        '\\"',
        "\\\\",
        "\\n",
        "é",
    ]
    for k in range(4096):
        var text = String()
        var want = String()
        for i in range(4):
            var j = (k >> (3 * i)) & 7
            text.write(escaped[j])
            want.write(symbols[j])
        _check(text, [want^])


def test_group_seams() raises:
    for n in range(130):
        var pre = String("x") * n
        var piece = String("é") * n
        var source = String("_", pre, "'a b'\\ \"", piece, '"  \t', "\\n", "!")
        _check(
            source[byte = 1 : source.byte_length() - 1],
            [String(pre, "a b ", piece), "\n"],
        )
        var plain = String("x", pre, " α", piece, " β x")
        var expected = List[String]()
        for item in plain.split(" "):
            expected.append(String(item))
        _check(plain, expected)


def test_errors() raises:
    comptime for p in range(7):
        for n in range(66):
            var pre = String("π") * n
            for suffix in ["\\", "\\a", "\\🙂"]:
                var text = String(pre, suffix)
                with assert_raises(error=OptionError.invalid_escape(2 * n)):
                    _ = split_command_line[1 << p](text)
                with assert_raises(error=OptionError.invalid_escape(2 * n)):
                    _ = split_command_line[1 << p, CommandQuoting.toggle](text)
            with assert_raises(error=OptionError.unclosed_quote(2 * n)):
                _ = split_command_line[1 << p](String(pre, "\"open'"))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
