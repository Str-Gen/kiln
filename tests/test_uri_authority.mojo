"""Authority insertion and removal never leak delimiters across components."""
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import URIEditor, URIView, URLError


def test_authority_grid() raises:
    for scheme in [String(""), "x:"]:
        for rest in [
            String(""),
            "relative",
            "/",
            "/a//b",
            "?q#",
            "p?x/y#z",
            "./a:b",
            "%2f#tail",
        ]:
            var input = scheme + rest
            var editor = URIEditor(input.as_bytes())
            editor.remove_authority()
            assert_equal(editor.encoded(), input)
            var adjusted = rest.copy()
            if rest and not (rest.startswith("/") or rest.startswith("?")):
                adjusted = String("/") + rest
            for host in [
                String(""),
                ":",
                "@",
                ":p@:",
                "user:p@h:007",
                "[::1]:80",
                "[vF.a:b]",
                "%2Fhost%3F",
                "a%40b@x%23y",
                "h:99999999999999999999999999",
            ]:
                var c = editor.copy()
                c.set_encoded_authority(host.as_bytes())
                var value = c.encoded()
                assert_equal(value, scheme + "//" + host + adjusted)
                assert_equal(len(c), value.byte_length())
                var view = URIView(value.as_bytes(), allow_relative=True)
                assert_true(view.authority.present())
                assert_equal(view.authority.encoded, host.as_bytes())
                c.set_encoded_authority("next".as_bytes())
                assert_equal(c.encoded(), scheme + "//next" + adjusted)
                c.remove_authority()
                assert_equal(c.encoded(), scheme + adjusted)
            assert_equal(editor.encoded(), input)


def test_disambiguate_double_slashes() raises:
    for n in range(1, 130):
        var path = String("/") * n + "x?//?#"
        var s = String("u://@host:") + path
        var editor = URIEditor[16](s.as_bytes())
        editor.remove_authority()
        var value = editor.encoded()
        var prefix = String("u:/.") if n > 1 else String("u:")
        assert_equal(value, prefix + path)
        var v = URIView(value.as_bytes())
        assert_true(not v.authority.present())
        editor.remove_authority()
        assert_equal(editor.encoded(), value)


def test_failure_offsets() raises:
    var s = String("a:rootless:part?flag#x")
    var editor = URIEditor(s.as_bytes())
    for name, e in [
        (String("a@@b"), URLError.invalid_character(2)),
        (String("a:8!"), URLError.invalid_port(3)),
        (String("%g0"), URLError.invalid_escape(1)),
        (String("u:%@h"), URLError.incomplete_escape(2)),
        (String("u@[::z]"), URLError.invalid_literal(2)),
        (String("[:]"), URLError.invalid_literal(0)),
        (String("ab/"), URLError.invalid_character(2)),
        (String("a?z"), URLError.invalid_character(1)),
        (String("a#q"), URLError.invalid_character(1)),
        (String("ä"), URLError.invalid_character(0)),
    ]:
        with assert_raises(error=e):
            editor.set_encoded_authority(name.as_bytes())
        assert_equal(editor.encoded(), s)
        assert_equal(len(editor), s.byte_length())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
