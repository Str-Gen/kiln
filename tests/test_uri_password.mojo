"""An empty password, an absent one and absent userinfo are distinct."""
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import URIEditor, URLError, URIView


def test_replace_password() raises:
    for old in [String(""), ":", "::", ":abc", ":a::b%40"]:
        for name in [String(""), "u%3A", "%40%2F", "a"]:
            for rest in [String(""), ":", "z:77", "[::1]", "[v1.a:b]:"]:
                var start = String("x://") + name
                var tail = String("@") + rest + "//a?@#?"
                var s = start + old + tail
                var editor = URIEditor(s.as_bytes())
                for password in [String(""), ":", "a:b::c", "!%3A%40%00"]:
                    editor.set_encoded_password(password.as_bytes())
                    var result = editor.encoded()
                    var info = name + ":" + password
                    assert_equal(result, String("x://") + info + tail)
                    assert_equal(len(editor), result.byte_length())
                    var v = URIView(result.as_bytes())
                    assert_equal(v.userinfo.encoded, info.as_bytes())
                editor.remove_password()
                editor.remove_password()
                var value = editor.encoded()
                assert_equal(value, start + tail)
                var view = URIView(value.as_bytes())
                assert_true(view.userinfo.present())
                assert_equal(view.userinfo.encoded, name.as_bytes())


def test_make_userinfo() raises:
    for source, suffix in [
        (String(""), String("")),
        (String("p?@#"), String("/p?@#")),
        (String("//:"), String(":")),
        (String("//[::1]:90"), String("[::1]:90")),
    ]:
        var e = URIEditor[64](source.as_bytes())
        e.remove_password()
        assert_equal(e.encoded(), source)
        e.set_encoded_password("p".as_bytes())
        assert_equal(e.encoded(), String("//:p@") + suffix)
        e.remove_password()
        assert_equal(e.encoded(), String("//@") + suffix)
        e.set_encoded_user("x".as_bytes())
        e.set_encoded_password("a::b".as_bytes())
        e.set_encoded_user("".as_bytes())
        assert_equal(e.encoded(), String("//:a::b@") + suffix)
        e.remove_userinfo()
        assert_equal(e.encoded(), String("//") + suffix)


def test_failed_password() raises:
    for s in [String("a:a"), "//u:w@x", "//[::1]:"]:
        var e = URIEditor(s.as_bytes())
        for item, err in [
            (String(":@"), URLError.invalid_character(1)),
            (String("a/b"), URLError.invalid_character(1)),
            (String("ü"), URLError.invalid_character(0)),
            (String("?"), URLError.invalid_character(0)),
            (String("a%0"), URLError.incomplete_escape(1)),
            (String("%g0"), URLError.invalid_escape(1)),
        ]:
            with assert_raises(error=err):
                e.set_encoded_password(item.as_bytes())
            assert_equal(e.encoded(), s)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
