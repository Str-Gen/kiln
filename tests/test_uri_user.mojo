"""Keep user text separate from passwords, host literals and paths."""
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import URIEditor, URIView, URLError


def test_replace_before_host() raises:
    for old in [String(""), "u", "%40", "old%3A"]:
        for password in [String(""), ":", ":p", ":a::b%40"]:
            for hp in [String(""), ":", "h:080", "[::1]", "[vF.a:b]:"]:
                var rest = hp + "/x:y?@#?"
                var s = String("z://") + old + password + "@" + rest
                var editor = URIEditor[16](s.as_bytes())
                for user in [String(""), "%3A", "A%40%2fb", "!$&'()*+,;=~-._"]:
                    editor.set_encoded_user(user.as_bytes())
                    var result = editor.encoded()
                    var info = user + password
                    assert_equal(result, String("z://") + info + "@" + rest)
                    var view = URIView(result.as_bytes())
                    assert_true(view.userinfo.present())
                    assert_equal(view.userinfo.encoded, info.as_bytes())
                    assert_equal(len(editor), result.byte_length())
                editor.remove_userinfo()
                editor.remove_userinfo()
                var v = editor.encoded()
                assert_equal(v, String("z://") + rest)
                assert_true(not URIView(v.as_bytes()).userinfo.present())


def test_create_and_remove() raises:
    for original, suffix in [
        (String(""), String("")),
        (String("q?r#c"), String("/q?r#c")),
        (String("?x"), String("?x")),
        (String("//x:08/p"), String("x:08/p")),
        (String("//[::1]:/"), String("[::1]:/")),
        (String("//:123"), String(":123")),
    ]:
        var editor = URIEditor(original.as_bytes())
        editor.remove_userinfo()
        assert_equal(editor.encoded(), original)
        editor.set_encoded_user("".as_bytes())
        var s = editor.encoded()
        assert_equal(s, String("//@") + suffix)
        assert_true(
            URIView(s.as_bytes(), allow_relative=True).userinfo.present()
        )
        editor.remove_userinfo()
        assert_equal(editor.encoded(), String("//") + suffix)


def test_user_rollback() raises:
    var s = String("x:root?@#")
    var editor = URIEditor(s.as_bytes())
    for item, err in [
        (String("a:"), URLError.invalid_character(1)),
        (String("@"), URLError.invalid_character(0)),
        (String("u/p"), URLError.invalid_character(1)),
        (String("u%"), URLError.incomplete_escape(1)),
        (String("u%3g"), URLError.invalid_escape(3)),
        (String("é"), URLError.invalid_character(0)),
    ]:
        with assert_raises(error=err):
            editor.set_encoded_user(item.as_bytes())
        assert_equal(editor.encoded(), s)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
