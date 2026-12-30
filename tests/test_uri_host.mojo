"""Host replacement preserves userinfo and port presence, even when empty."""
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import URIEditor, URIView, URLError


def test_replace_and_clear() raises:
    for info in [String(""), "@", "u%40@", ":p::q@", "%3a:@"]:
        for port in [String(""), ":", ":0008", ":99999999999999999999999"]:
            var prefix = String("x://") + info
            var suffix = port + "//path?x:y#@"
            var s = prefix + "initial" + suffix
            var e = URIEditor[8](s.as_bytes())
            for h in [
                String(""),
                "%3A",
                "[::1]",
                "[vF.a:b]",
                "[::ffff:192.0.2.1]",
                "127.0.0.1",
                "x%2f%40%00",
                "",
            ]:
                e.set_encoded_host(h.as_bytes())
                var value = e.encoded()
                assert_equal(value, prefix + h + suffix)
                assert_equal(len(e), value.byte_length())
                var v = URIView(value.as_bytes())
                assert_true(v.host.present())
                assert_equal(v.host.encoded, h.as_bytes())
                assert_equal(v.port.present(), Bool(port))
                assert_equal(v.userinfo.present(), Bool(info))
                var c = e.copy()
                c.remove_host()
                c.remove_host()
                var empty = c.encoded()
                assert_equal(empty, prefix + suffix)
                assert_true(URIView(empty.as_bytes()).host.present())
                assert_equal(e.encoded(), value)


def test_missing_authority() raises:
    var e = URIEditor("x:a:b?#".as_bytes())
    e.remove_host()
    assert_equal(e.encoded(), "x:a:b?#")
    e.set_encoded_host("".as_bytes())
    assert_equal(e.encoded(), "x:///a:b?#")
    e.set_encoded_host("[::]".as_bytes())
    e.set_encoded_user("id".as_bytes())
    e.set_encoded_password(":".as_bytes())
    e.remove_host()
    assert_equal(e.encoded(), "x://id::@/a:b?#")
    e.remove_authority()
    assert_equal(e.encoded(), "x:/a:b?#")


def test_failure_offsets() raises:
    for initial in [String("x:p"), "//:ab@[::1]:90/p"]:
        var e = URIEditor(initial.as_bytes())
        for h, err in [
            (String("h:90"), URLError.invalid_character(1)),
            (String("a@b"), URLError.invalid_character(1)),
            (String("::1"), URLError.invalid_character(0)),
            (String("a/"), URLError.invalid_character(1)),
            (String("q%0"), URLError.incomplete_escape(1)),
            (String("[]"), URLError.invalid_literal(0)),
            (String("[::1"), URLError.invalid_literal(0)),
            (String("[v1.]"), URLError.invalid_literal(0)),
            (String("[::1]:88"), URLError.invalid_character(5)),
            (String("[::1]x"), URLError.invalid_character(5)),
        ]:
            with assert_raises(error=err):
                e.set_encoded_host(h.as_bytes())
            assert_equal(e.encoded(), initial)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
