"""Help is deterministic, independent of option values and UTF-8 safe."""

from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import OptionSchema, OptionKind, OptionError


def test_names_and_ownership() raises:
    var s = OptionSchema()
    assert_equal(s.help_text(), "")
    var label = String("  Read\tfiles  in\r\norder ")
    s.add("input", "i", description=label)
    s.add("quiet", "q", kind=OptionKind.flag, description="Suppress logs")
    s.add("tag", kind=OptionKind.composing, description="Label")
    s.add("color", implicit_value=String("auto"), description="Mode")
    s.add("host", default_value=String("private"), description="  ")
    label = String()
    var clone = s.copy()
    var text = clone.help_text()
    clone.add("more")
    assert_equal(text, s.help_text())
    assert_equal(
        text,
        (
            "  -i [ --input ] arg    Read files in order\n"
            "  -q [ --quiet ]        Suppress logs\n"
            "  --tag arg             Label\n"
            "  --color [arg]         Mode\n"
            "  --host arg\n"
        ),
    )
    assert_true(clone.help_text().startswith(text))
    assert_equal(label, "")


def test_wrap() raises:
    var s = OptionSchema()
    s.add("a", kind=OptionKind.flag, description="abc de fghij k")
    s.add("longer", description="x y")
    assert_equal(
        s.help_text(column=6, width=11),
        (
            "  --a abc\n"
            "      de\n"
            "      fghij\n"
            "      k\n"
            "  --longer arg\n"
            "      x y\n"
        ),
    )
    var t = OptionSchema()
    t.add("x", kind=OptionKind.flag, description="é🦊🐈δ日 a")
    assert_equal(
        t.help_text(column=5, width=7),
        "  --x\n     é🦊\n     🐈δ\n     日\n     a\n",
    )
    assert_equal(t.help_text(width=2), "  --x\n é\n 🦊\n 🐈\n δ\n 日\n a\n")


def test_width_sweep() raises:
    var word = String("é🙂Z") * 100
    var s = OptionSchema()
    s.add("path", description=word)
    for width in range(2, 98):
        var column = width // 2
        var lines = s.help_text(width=width, column=column)
        var rebuilt = String()
        var i = 0
        for line in lines.splitlines():
            if i or line.count_codepoints() > column:
                var start = column
                if i == 0 and column <= 12:
                    i += 1
                    continue
                assert_true(line.count_codepoints() <= width)
                rebuilt.write(line[byte=start:])
            i += 1
        assert_equal(rebuilt, word)


def test_invalid_layout() raises:
    var s = OptionSchema()
    for args in [(-1, 0), (0, 0), (1, 0), (2, -1), (4, 4), (4, 6)]:
        with assert_raises(error=OptionError.invalid_layout()):
            _ = s.help_text(width=args[0], column=args[1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
