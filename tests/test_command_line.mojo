from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import OptionSchema, OptionKind, OptionError


def options() raises OptionError -> OptionSchema:
    var s = OptionSchema()
    s.add("verbose", "v", kind=OptionKind.flag)
    s.add("quiet", "q", kind=OptionKind.flag)
    s.add("count", "c")
    s.add("title", "t")
    return s^


def test_long_short_and_terminator() raises:
    var s = options()
    var args: List[String] = [
        "ignore",
        "in",
        "-vqc-45",
        "--title=mañana=5",
        "-t",
        "",
        "--count",
        "-7",
        "-",
        "--",
        "--quiet",
        "-v",
        "",
        "--bad",
    ]
    var parsed = s.command_line(ImmSpan(args)[1 : len(args) - 1])
    args.clear()
    var keys: List[String] = [
        "",
        "verbose",
        "quiet",
        "count",
        "title",
        "title",
        "count",
        "",
        "",
        "",
        "",
    ]
    var values: List[String] = [
        "in",
        "1",
        "1",
        "-45",
        "mañana=5",
        "",
        "-7",
        "-",
        "--quiet",
        "-v",
        "",
    ]
    var positions: List[Int] = [0, 1, 1, 1, 2, 3, 5, 7, 9, 10, 11]
    assert_equal(len(parsed), len(keys))
    for i in range(len(parsed)):
        ref a = parsed[i]
        assert_equal(a.name, keys[i])
        assert_equal(a.value, values[i])
        assert_equal(a.position, positions[i])
    assert_equal(len(s.command_line(args)), 0)
    var caught = False
    try:
        _ = parsed[len(parsed)].position
    except e:
        assert_equal(e, OptionError.index_out_of_range(len(parsed)))
        caught = True
    assert_true(caught)


def fail(args: List[String], expected: OptionError) raises:
    var caught = False
    try:
        _ = options().command_line(args)
    except e:
        assert_equal(e, expected)
        caught = True
    assert_true(caught)


def test_missing_value_and_exact_names() raises:
    fail(["x", "--ver"], OptionError.unknown_option(1))
    fail(["x", "--Verbose"], OptionError.unknown_option(1))
    fail(["-vqz"], OptionError.unknown_option(0))
    fail(["-vé"], OptionError.unknown_option(0))
    fail(["-v", "--title="], OptionError.missing_value(1))
    fail(["--verbose=0"], OptionError.unexpected_value(0))
    fail(["-c"], OptionError.missing_value(0))
    fail(["-c", "--"], OptionError.missing_value(0))
    fail(["--title", "-q"], OptionError.missing_value(0))
    fail(["--title", "--unknown"], OptionError.missing_value(0))


def test_sticky_switch_model() raises:
    var s = options()
    for n in range(1, 100):
        var arg = String("-")
        for j in range(n):
            arg += "v" if j % 3 else "q"
        arg += "tø-ç"
        var args: List[String] = [arg^]
        var src = s.command_line(args)
        assert_equal(len(src), n + 1)
        for j in range(n):
            assert_equal(src[j].name, String("verbose" if j % 3 else "quiet"))
        assert_equal(src[n].value, "ø-ç")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
