"""Scheme changes keep URI component boundaries stable."""
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import URLError, URIEditor, URIView


def test_empty_and_detached() raises:
    var edit = URIEditor()
    assert_equal(len(edit), 0)
    edit.remove_scheme()
    assert_equal(edit.encoded(), String(""))
    edit.set_scheme("X".as_bytes())
    var saved = edit.encoded()
    var other = edit.copy()
    edit.set_scheme("A+1.b-9".as_bytes())
    other.remove_scheme()
    assert_equal(edit.encoded(), String("A+1.b-9:"))
    assert_equal(len(edit), 8)
    assert_equal(saved, String("X:"))
    assert_equal(len(other), 0)


def test_all_bytes_and_rollback() raises:
    var base = String("//user:pass@Host:080/abc%2Fdef?k=1&#")
    var edit = URIEditor(base.as_bytes())
    with assert_raises(error=URLError.invalid_scheme(0)):
        edit.set_scheme("".as_bytes())
    for i in range(256):
        var letter = 65 <= i <= 90 or 97 <= i <= 122
        for k in range(2):
            var raw = List[UInt8](length=k + 1, fill=65)
            raw[k] = UInt8(i)
            if letter or (
                k == 1 and (48 <= i <= 57 or i == 43 or i == 45 or i == 46)
            ):
                edit.set_scheme(raw)
                var name = String(unsafe_from_utf8=raw)
                assert_equal(edit.encoded(), name + ":" + base)
                edit.remove_scheme()
            else:
                with assert_raises(error=URLError.invalid_scheme(k)):
                    edit.set_scheme(raw)
            assert_equal(edit.encoded(), base)


def test_relative_colons() raises:
    for first in [String("x"), "x:y:z", "1:3", "::", "x%3a:b", "%00:%CF%80"]:
        for suffix in ["", "/p:q", "?q:#x:y", "///:?#"]:
            var full = String("AbC:") + first + suffix
            var edit = URIEditor(full.as_bytes())
            edit.remove_scheme()
            edit.remove_scheme()
            var result = edit.encoded()
            assert_equal(result, first.replace(":", "%3A") + suffix)
            var v = URIView(result.as_bytes(), allow_relative=True)
            assert_true(not v.scheme.present())
            assert_true(not v.authority.present())
            assert_equal(len(edit), result.byte_length())


def test_complete_views_and_widths() raises:
    for rest in [
        "",
        "?",
        "#",
        "?#",
        "//",
        "//:?#",
        "//[::1]:/a:b?%2f#",
        "/a:b/c",
        "./first:colon",
        "../x:y",
        "x%3Ay//z?#",
    ]:
        var long = String(rest) + String("a") * 73
        var guarded = String("!") + long + "!"
        var view = guarded.as_bytes()
        comptime for w in [1, 2, 4, 8, 16, 32, 64]:
            var editor = URIEditor[w](view[1 : len(view) - 1])
            assert_equal(editor.encoded(), long)
            editor.set_scheme("HTTPS".as_bytes())
            assert_equal(editor.encoded(), String("HTTPS:") + long)
            editor.remove_scheme()
            assert_equal(editor.encoded(), long)
    with assert_raises(error=URLError.invalid_scheme(0)):
        _ = URIEditor("1bad:a".as_bytes())
    with assert_raises(error=URLError.invalid_escape(4)):
        _ = URIEditor("x:a%z0".as_bytes())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
