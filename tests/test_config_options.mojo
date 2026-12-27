from std.testing import TestSuite, assert_equal, assert_true
from datastructures import OptionSchema, OptionKind, OptionError, parse_ini


def options() raises OptionError -> OptionSchema:
    var s = OptionSchema()
    s.add("root")
    s.add("ui.dark", kind=OptionKind.flag)
    s.add("ui.font", kind=OptionKind.composing)
    s.add("ui.theme.hue")
    return s^


def test_order_comments_and_repeats() raises:
    var s = options()
    var input = String(
        " # start\r\nroot=\t# blank\n[ui.]\n font=é=5"
        " ;#blue\ndark=off\n[ui]\rfont = 2\r\n[ui.theme]\nhue = # ignored"
    )
    var cfg = s.config(input)
    input = String("changed")
    assert_equal(input, "changed")
    assert_equal(len(cfg), 5)
    var names: List[String] = [
        "root",
        "ui.font",
        "ui.dark",
        "ui.font",
        "ui.theme.hue",
    ]
    var values: List[String] = ["", "é=5 ;", "0", "2", ""]
    var lines: List[Int] = [2, 4, 5, 7, 9]
    for i in range(len(cfg)):
        assert_equal(cfg[i].name, names[i])
        assert_equal(cfg[i].value, values[i])
        assert_equal(cfg[i].position, lines[i])
    var flags = s.config(
        "[ui]\ndark=YeS\ndark=0\ndark=\ndark=On\ndark=FalSe\ndark=NO"
    )
    for i in range(len(flags)):
        var enable = i == 0 or i == 2 or i == 3
        assert_equal(flags[i].value, String("1" if enable else "0"))


def test_ini_intersection() raises:
    var s = options()
    assert_equal(len(s.config("")), 0)
    for i in range(129):
        var text = String(t"root = {i}\n[ui]\nfont=sans {i}=v")
        var field = parse_ini(text)
        var got = s.config(text)
        assert_equal(len(got), 2)
        assert_equal(got[0].value, field[""]["root"])
        assert_equal(got[1].value, field["ui"]["font"])


def test_errors_have_physical_lines() raises:
    var s = options()
    var bad: List[String] = [
        "[]",
        "[ui",
        "=",
        "bad",
        "[.x]",
        "w=7",
        "ui.dark=2",
        "ui.dark=whatever",
    ]
    for i in range(len(bad)):
        var caught = False
        try:
            _ = s.config(String("root=ok\n\r\n# hi\n") + bad[i])
        except err:
            if i < 5:
                assert_equal(err, OptionError.invalid_config(4))
            elif i == 5:
                assert_equal(err, OptionError.unknown_option(4))
            else:
                assert_equal(err, OptionError.invalid_flag(4))
            caught = True
        assert_true(caught)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
