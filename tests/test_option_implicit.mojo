"""Implicit, explicit and default command-line values have different precedence."""

from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import OptionError, OptionKind, OptionSchema, OptionSource


def _schema() raises -> OptionSchema:
    var s = OptionSchema()
    s.add(
        "level",
        "l",
        implicit_value=String("auto"),
        default_value=String("none"),
    )
    s.add("quiet", "q", kind=OptionKind.flag)
    s.add(
        "file", "f", kind=OptionKind.composing, implicit_value=String("stdin")
    )
    s.positional("file", -1)
    return s^


def test_precedence_and_consumption() raises:
    var s = _schema()
    var sources = List[OptionSource]()
    var defaults = s.resolve(sources)
    assert_true(defaults.defaulted("level"))
    assert_equal(defaults.value("level"), "none")
    var args: List[String] = [
        "-ql",
        "--file",
        "-f",
        "other",
        "-fhere",
        "--",
        "-q",
    ]
    sources.append(s.command_line(args))
    sources.append(s.config("level = 7\nfile = extra"))
    var got = s.resolve(sources)
    assert_equal(got.value("level"), "auto")
    assert_false(got.defaulted("level"))
    assert_equal(got.value("quiet"), "1")
    assert_equal(got.count("file"), 5)
    var files: List[String] = ["stdin", "other", "here", "-q", "extra"]
    for i in range(len(files)):
        assert_equal(got.value("file", i), files[i])
    sources.reverse()
    assert_equal(s.resolve(sources).value("level"), "7")


def test_greedy_next_token_and_terminator() raises:
    var s = _schema()
    var choices: List[String] = ["-7", "-", "", "=ok", "朝", "ordinary"]
    for name in [String("--level"), String("-l")]:
        for text in choices:
            var args: List[String] = [name.copy(), text.copy()]
            var src = s.command_line(args)
            assert_equal(len(src), 1)
            assert_equal(src[0].value, text)
            assert_equal(src[0].position, 0)
        var one: List[String] = [name.copy()]
        assert_equal(s.command_line(one)[0].value, "auto")
        one.append("--")
        one.append("-l")
        var observed = s.command_line(one)
        assert_equal(observed[0].value, "auto")
        assert_equal(observed[1].value, "-l")
        assert_equal(observed[1].name, "file")
        assert_equal(observed[1].position, 2)


def test_errors_and_explicit_empty_default() raises:
    var s = _schema()
    with assert_raises(error=OptionError.invalid_declaration()):
        s.add("flag", "x", kind=OptionKind.flag, implicit_value=String(""))
    s.add("empty", "x", required=True, implicit_value=String(""))
    var inputs = List[OptionSource]()
    with assert_raises(error=OptionError.required(3)):
        _ = s.resolve(inputs)
    var bare: List[String] = ["--empty"]
    inputs.append(s.command_line(bare))
    assert_equal(s.resolve(inputs).value("empty"), "")
    inputs.clear()
    var twice: List[String] = ["--empty", "--empty=text"]
    inputs.append(s.command_line(twice))
    with assert_raises(error=OptionError.repeated(0, 1)):
        _ = s.resolve(inputs)
    var unknown: List[String] = ["-l", "--missing"]
    with assert_raises(error=OptionError.unknown_option(1)):
        _ = s.command_line(unknown)
    var missing: List[String] = ["--level="]
    with assert_raises(error=OptionError.missing_value(0)):
        _ = s.command_line(missing)
    assert_equal(s.config("level=")[0].value, "")


def test_repeated_bare_values_never_replace_a_scalar() raises:
    var s = _schema()
    for first in [String("--level=3"), String("-l"), String("--level")]:
        for second in [String("-l5"), String("-l"), String("--level")]:
            var args: List[String] = [first.copy(), second.copy()]
            var inputs = List[OptionSource]()
            inputs.append(s.command_line(args))
            assert_equal(len(inputs[0]), 2)
            with assert_raises(error=OptionError.repeated(0, 1)):
                _ = s.resolve(inputs)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
