"""Select spellings without changing occurrence identity or value precedence."""

from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import OptionSchema, OptionKind, OptionStyle, OptionError


def _schema() raises -> OptionSchema:
    var s = OptionSchema()
    s.add("verbose", "v", kind=OptionKind.flag)
    s.add("verify", "x", kind=OptionKind.flag)
    s.add("quiet", "q", kind=OptionKind.flag)
    s.add("jobs", "j")
    s.add("color", "c", implicit_value=String("auto"))
    return s^


def test_guess_prefers_exact_then_unique() raises:
    var s = _schema()
    var args: List[String] = ["-q", "--ver"]
    with assert_raises(error=OptionError.unknown_option(1)):
        _ = s.command_line(args)
    with assert_raises(error=OptionError.ambiguous_option(1)):
        _ = s.command_line[OptionStyle.guess](args)
    s.add("ver", kind=OptionKind.flag)
    args.append("--veri")
    args.append("--jo=4")
    var parsed = s.command_line[style=OptionStyle.guess](args)
    assert_equal(parsed[1].name, "ver")
    assert_equal(parsed[2].name, "verify")
    assert_equal(parsed[3].name, "jobs")
    assert_equal(parsed[3].value, "4")
    args[1] = "--=text"
    with assert_raises(error=OptionError.unknown_option(1)):
        _ = s.command_line[OptionStyle.guess](args)
    args[1] = "--VERB"
    with assert_raises(error=OptionError.unknown_option(1)):
        _ = s.command_line[OptionStyle.guess](args)


def test_select_value_boundaries_with_style() raises:
    var s = _schema()
    var args: List[String] = ["--jobs", "-v", "/q", "--color", "/v", "--", "/x"]
    with assert_raises(error=OptionError.missing_value(0)):
        _ = s.command_line[OptionStyle.exact](args)
    var long = s.command_line[OptionStyle.long_only](args)
    assert_equal(len(long), 4)
    assert_equal(long[0].value, "-v")
    assert_equal(long[1].name, "")
    assert_equal(long[2].value, "/v")
    assert_equal(long[3].value, "/x")
    var slash = s.command_line[OptionStyle.slash](args)
    assert_equal(len(slash), 5)
    assert_equal(slash[0].value, "-v")
    assert_equal(slash[1].name, "quiet")
    assert_equal(slash[2].value, "auto")
    assert_equal(slash[3].name, "verbose")
    assert_equal(slash[4].name, "")
    assert_equal(slash[4].position, 6)


def test_no_sticky_slash_or_partial_results() raises:
    var s = _schema()
    var args: List[String] = ["/", "/qv", "/j4"]
    with assert_raises(error=OptionError.unexpected_value(1)):
        _ = s.command_line[OptionStyle.slash](args)
    args[1] = "/j"
    with assert_raises(error=OptionError.missing_value(1)):
        _ = s.command_line[OptionStyle.slash](args)
    args[1] = "/z"
    with assert_raises(error=OptionError.unknown_option(1)):
        _ = s.command_line[OptionStyle.slash](args)
    args[1] = "/q"
    var got = s.command_line[OptionStyle.slash](args)
    assert_equal(got[0].value, "/")
    assert_equal(got[1].name, "quiet")
    assert_equal(got[2].value, "4")
    assert_equal(len(s.command_line(args)), 3)


def _shared[mode: OptionStyle]() raises:
    var s = _schema()
    s.add("file", kind=OptionKind.composing)
    s.positional("file", -1)
    var empty = List[String]()
    assert_equal(len(s.command_line[mode](empty)), 0)
    for mask in range(256):
        var args = List[String]()
        var expected = List[String]()
        for i in range(8):
            if (mask >> i) & 1:
                args.append("--jobs=" + String(i))
                expected.append("jobs")
            else:
                args.append(String(i))
                expected.append("file")
        args.append("--")
        args.append("--ver")
        var src = s.command_line[mode](args)
        assert_equal(len(src), 9)
        for i in range(8):
            assert_equal(src[i].name, expected[i])
            assert_equal(src[i].value, String(i))
            assert_equal(src[i].position, i)
        assert_equal(src[8].name, "file")
        assert_equal(src[8].value, "--ver")


def test_common_grammar() raises:
    comptime for style in [
        OptionStyle.exact,
        OptionStyle.guess,
        OptionStyle.long_only,
        OptionStyle.slash,
    ]:
        _shared[style]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
