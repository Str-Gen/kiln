"""Prefix stripping, literal values and source precedence without process I/O."""

from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import OptionSchema, OptionKind, OptionError, OptionSource


def _options() raises OptionError -> OptionSchema:
    var s = OptionSchema()
    s.add("host", "h")
    s.add("ui.dark", kind=OptionKind.flag)
    s.add("font_name", kind=OptionKind.composing)
    s.add("font-name")
    return s^


def test_literal_fields() raises:
    var entries: List[Tuple[String, String]] = [
        ("APP_", "ignore"),
        ("app_HOST", "skip"),
        ("APP_HoST", "  x=é#z "),
        ("APP_FONT_NAME", ""),
        ("APP_UI.DARK", "yEs"),
        ("APP_FONT_NAME", "a\0b"),
        ("APP_FONT-NAME", "z"),
    ]
    var got = _options().environment(entries, "APP_")
    entries.clear()
    var names: List[String] = [
        "host",
        "font_name",
        "ui.dark",
        "font_name",
        "font-name",
    ]
    var values: List[String] = ["  x=é#z ", "", "1", "a\0b", "z"]
    assert_equal(len(got), 5)
    for i in range(len(got)):
        assert_equal(got[i].name, names[i])
        assert_equal(got[i].value, values[i])
        assert_equal(got[i].position, i + 2)
    assert_equal(len(_options().environment(entries, "")), 0)


def test_simple_model() raises:
    var s = OptionSchema()
    var names = Dict[String, Int]()
    var entries = List[Tuple[String, String]]()
    for i in range(120):
        var key = String("var_", i)
        s.add(key)
        names[key^] = i
    var state = UInt64(20261230)
    for i in range(1027):
        state = state * 6364136223846793005 + 1442695040888963407
        var prefix = String("π_" if i % 3 else "π-")
        entries.append(
            (prefix + String("VaR_", Int(state >> 33) % 120), String(i))
        )
    var got = s.environment(entries, "π_")
    var index = 0
    for i in range(len(entries)):
        ref key = entries[i][0]
        if key.startswith("π_"):
            var want = key[byte=3:].lower()
            assert_equal(got[index].position, i)
            assert_equal(names[got[index].name], names[want])
            assert_equal(got[index].value, entries[i][1])
            index += 1
    assert_equal(len(got), index)


def test_resolution_and_invalid_inputs() raises:
    var s = _options()
    var entries: List[Tuple[String, String]] = [
        ("HOST", "app"),
        ("FONT_NAME", "env"),
        ("UI.DARK", ""),
    ]
    var args: List[String] = ["--host=cli", "--font_name=top"]
    var sources = List[OptionSource]()
    sources.append(s.command_line(args))
    sources.append(s.environment(entries, ""))
    sources.append(s.config("host=file\nfont_name=last"))
    var values = s.resolve(sources)
    assert_equal(values.value("host"), "cli")
    assert_equal(values.value("ui.dark"), "1")
    assert_equal(values.value("font_name", 1), "env")
    assert_equal(values.value("font_name", 2), "last")
    entries.append(("Host", "again"))
    var duplicate = List[OptionSource]()
    duplicate.append(s.environment(entries, ""))
    with assert_raises(error=OptionError.repeated(0, 3)):
        _ = s.resolve(duplicate)
    for name in ["APP_H", "APP_X", "APP_1", "APP_É", "APP_K"]:
        var bad: List[Tuple[String, String]] = [
            ("skip", "1"),
            (String(name), ""),
        ]
        with assert_raises(error=OptionError.unknown_option(1)):
            _ = s.environment(bad, "APP_")
    entries.append(("UI.DARK", " on "))
    with assert_raises(error=OptionError.invalid_flag(4)):
        _ = s.environment(entries, "")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
