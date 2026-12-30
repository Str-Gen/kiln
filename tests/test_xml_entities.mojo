"""Reference grammar, XML character ranges and ordered SIMD hits."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import unescape_xml, XMLError


def test_references() raises:
    assert_equal(unescape_xml(""), "")
    assert_equal(unescape_xml("&amp;&lt;&gt;&quot;&apos;"), "&<>\"'")
    assert_equal(unescape_xml("&amp;lt;&amp;#97;"), "&lt;&#97;")
    assert_equal(unescape_xml("&#x00041;"), "A")
    assert_equal(unescape_xml("&#x1F642;&#x1f642;&#128578;"), "🙂🙂🙂")
    assert_equal(unescape_xml("&#9;&#10;&#13;"), "\t\n\r")
    assert_equal(unescape_xml("α\r\n\t \r\n\nΩ\r"), "α\n\t \n\nΩ\n")
    assert_equal(
        unescape_xml[1, True]("\t\r\n\n\r&#9;&#10;&#13;"), "    \t\n\r"
    )
    assert_equal(unescape_xml[1, True]("]]>"), "]]>")
    assert_equal(unescape_xml("]]&gt;"), "]]>")
    for n in [
        9,
        10,
        13,
        32,
        127,
        255,
        2047,
        2048,
        0xD7FF,
        0xE000,
        0xFFFD,
        0x10000,
        0x1FFFF,
        0x10FFFF,
    ]:
        assert_equal(unescape_xml(String("&#", n, ";")), chr(n))
    assert_equal(unescape_xml(String("&#", String("0") * 4096, "65;")), "A")


def test_bad_references() raises:
    var bad: List[String] = [
        "&",
        "&&",
        "&amp",
        "&Apos;",
        "&;",
        "&x;",
        "&ampx;",
        "&é;",
        "&a b;",
        "&#;",
        "&#x;",
        "&#X1;",
        "&#xG;",
        "&#-1;",
        "&#+1;",
        "&# 9;",
        "&#09",
        "&#x110000;",
        "&#0;",
        "&#1;",
        "&#31;",
        "&#xD800;",
        "&#xDfff;",
        "&#xfffe;",
        "&#xFFFF;",
        "&#1114112;",
        String("&#", String("9") * 4096, ";"),
    ]
    for item in bad:
        var input = String("é猫&amp;", item)
        with assert_raises(error=XMLError.reference(10)):
            _ = unescape_xml(input)
    for cp in [0, 1, 8, 11, 12, 14, 31, 0xFFFE, 0xFFFF]:
        with assert_raises(error=XMLError.character(2)):
            _ = unescape_xml(String("α", chr(cp)))
    with assert_raises(error=XMLError.markup(1)):
        _ = unescape_xml("x]]>")
    with assert_raises(error=XMLError.markup(4)):
        _ = unescape_xml[16, True]("🙂<")


def _sweep[width: Int]() raises:
    var pad = String("z") * 132
    for start in range(65):
        for size in range(132):
            var lead = pad[byte=:size]
            var input = String(
                pad[byte=:start], lead, "&lt;\r\n&amp;&#x1f642;＞\t&#13;\r"
            )
            assert_equal(
                unescape_xml[width](input[byte=start:]),
                String(lead, "<\n&🙂＞\t\r\n"),
            )
            assert_equal(
                unescape_xml[width, True](input[byte=start:]),
                String(lead, "< &🙂＞ \r "),
            )
        for tail in ["<", "]]>", "&no;", "\x01", "&#0;", "\uffff"]:
            var input = String(pad[byte=:start], tail, pad)
            var err = XMLError.character(start)
            if tail == "<" or tail == "]]>":
                err = XMLError.markup(start)
            elif tail == "&no;" or tail == "&#0;":
                err = XMLError.reference(start)
            with assert_raises(error=err):
                _ = unescape_xml[width](input)


def test_lanes_and_slices() raises:
    comptime for k in range(7):
        _sweep[1 << k]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
