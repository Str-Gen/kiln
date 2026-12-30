"""Distinguish no query from an empty query across repeated edits."""
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    URIEditor,
    URIView,
    URLError,
    QueryEditor,
    percent_decode,
)


def test_absent_and_empty() raises:
    for root in [String(""), "x:", "x://u@h:82/a", "//", "//h//b", "./x:y"]:
        for end in [String(""), "#", "#?a=b%23"]:
            var before = root + end
            var uri = URIEditor(before.as_bytes())
            uri.remove_query()
            assert_equal(uri.encoded(), before)
            for s in [
                "",
                "?",
                "=",
                "&&",
                "&=&&",
                "a=1&a=2",
                "x?x/y",
                "a:%2f+",
                "%23",
                "%00%01",
            ]:
                uri.set_encoded_query(s.as_bytes())
                var value = uri.encoded()
                assert_equal(value, root + "?" + s + end)
                assert_equal(len(uri), value.byte_length())
                var view = URIView(value.as_bytes(), allow_relative=True)
                assert_true(view.query.present())
                assert_equal(view.query.encoded, s.as_bytes())
                assert_equal(view.fragment.present(), Bool(end))
            uri.remove_query()
            assert_equal(uri.encoded(), before)


def test_all_octets_and_fields() raises:
    var raw = List[UInt8]()
    for i in range(256):
        raw.append(UInt8(i))
    var uri = URIEditor("x:/z?old#tail".as_bytes())
    uri.set_query(raw)
    var output = uri.encoded()
    var parsed = URIView(output.as_bytes())
    assert_equal(percent_decode(parsed.query.encoded), raw)
    assert_equal(parsed.fragment.encoded, StringSpan("tail").as_bytes())
    uri.set_query("[]".as_bytes())
    assert_equal(uri.encoded(), String("x:/z?%5B%5D#tail"))
    uri.set_query("a=?+&b=# %23".as_bytes())
    assert_equal(uri.encoded(), String("x:/z?a=?+&b=%23%20%2523#tail"))
    var fields = QueryEditor()
    fields.append("x&y".as_bytes(), "1#".as_bytes())
    fields.append("flag".as_bytes())
    uri.set_encoded_query(fields.encoded().as_bytes())
    assert_equal(uri.encoded(), String("x:/z?x%26y=1%23&flag#tail"))
    uri.set_query("".as_bytes())
    assert_equal(uri.encoded(), String("x:/z?#tail"))


def _lanes[w: Int]() raises:
    var uri = URIEditor[w]("#".as_bytes())
    for i in range(140):
        var padded = String("!") + String("p") * i + "%2f:x?&=!"
        var bytes = padded.as_bytes()
        uri.set_encoded_query(bytes[1 : len(bytes) - 1])
        var before = uri.encoded()
        assert_equal(before, String("?") + String("p") * i + "%2f:x?&=#")
        for tail in ["#", "[", " ", "]", "π"]:
            var bad = String("p") * i + tail
            with assert_raises(error=URLError.invalid_character(i)):
                uri.set_encoded_query(bad.as_bytes())
        var broken = String("p") * i + "%2q"
        with assert_raises(error=URLError.invalid_escape(i + 2)):
            uri.set_encoded_query(broken.as_bytes())
        assert_equal(uri.encoded(), before)
        uri.remove_query()
        assert_equal(uri.encoded(), String("#"))


def test_scans_and_rollback() raises:
    comptime for w in [1, 2, 4, 8, 16, 32, 64]:
        _lanes[w]()


def test_combined_edits() raises:
    var editor = URIEditor[16]()
    editor.set_path("file:0".as_bytes())
    editor.set_query("tag#123".as_bytes())
    editor.set_scheme("custom".as_bytes())
    editor.set_encoded_authority("u:p@h:80".as_bytes())
    assert_equal(
        editor.encoded(), String("custom://u:p@h:80/file%3A0?tag%23123")
    )
    editor.set_encoded_path("//cdn/a".as_bytes())
    editor.remove_scheme()
    editor.remove_authority()
    assert_equal(editor.encoded(), String("/.//cdn/a?tag%23123"))
    editor.remove_query()
    editor.set_encoded_path("".as_bytes())
    assert_equal(len(editor), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
