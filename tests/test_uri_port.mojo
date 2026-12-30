"""Port text and failure offsets at every alignment and vector boundary."""
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import URIEditor, URIView, URLError


def test_replace_and_remove() raises:
    for info in [String(""), "@", "x%3A:y::z@"]:
        for host in [String(""), "x%2F", "[::1]", "[vF.a:b]"]:
            var prefix = String("z://") + info + host
            var tail = String("//path:0?@#:")
            for old in [String(""), ":", ":09"]:
                var s = prefix + old + tail
                var e = URIEditor(s.as_bytes())
                for port in [String(""), "0", "080", "65536", String("9") * 70]:
                    e.set_port(port.as_bytes())
                    var value = e.encoded()
                    assert_equal(value, prefix + ":" + port + tail)
                    assert_equal(len(e), value.byte_length())
                    var view = URIView(value.as_bytes())
                    assert_true(view.port.present())
                    assert_equal(view.port.encoded, port.as_bytes())
                    assert_equal(view.host.encoded, host.as_bytes())
                e.remove_port()
                e.remove_port()
                var value = e.encoded()
                assert_equal(value, prefix + tail)
                assert_true(not URIView(value.as_bytes()).port.present())


def test_new_authority() raises:
    var e = URIEditor("a:x:y?flag".as_bytes())
    e.remove_port()
    assert_equal(e.encoded(), "a:x:y?flag")
    e.set_port("".as_bytes())
    assert_equal(e.encoded(), "a://:/x:y?flag")
    e.remove_port()
    assert_equal(e.encoded(), "a:///x:y?flag")
    e.set_port("08".as_bytes())
    e.set_encoded_host("[::1]".as_bytes())
    e.set_encoded_password(":".as_bytes())
    e.set_encoded_user("x".as_bytes())
    assert_equal(e.encoded(), "a://x::@[::1]:08/x:y?flag")
    e.remove_host()
    e.remove_port()
    e.remove_password()
    e.remove_userinfo()
    assert_equal(e.encoded(), "a:///x:y?flag")


def _check[w: Int]() raises:
    var data = List[UInt8](length=258, fill=48)
    var e = URIEditor[w]("r?s#".as_bytes())
    for i in range(256):
        data[1] = UInt8(i)
        if i >= 48 and i <= 57:
            continue
        with assert_raises(error=URLError.invalid_port(0)):
            e.set_port(data[1:131])
        assert_equal(e.encoded(), "r?s#")
    data[1] = 48
    for i in range(130):
        var offset = 1 + (i % 64)
        var span = data[offset : offset + i]
        e.set_port(span)
        var value = e.encoded()
        assert_equal(value, String("//:") + String("0") * i + "/r?s#")
        var bytes = value.as_bytes()
        var view = URIView[bytes.origin, w](bytes, allow_relative=True)
        assert_equal(view.port.encoded, span)
        if i:
            data[offset + i - 1] = 58
            with assert_raises(error=URLError.invalid_port(i - 1)):
                e.set_port(data[offset : offset + i])
            data[offset + i - 1] = 48
            assert_equal(e.encoded(), value)
        # Check the first offending lane with another failure after it.
        data[offset + i] = 47
        data[offset + 130] = 58
        with assert_raises(error=URLError.invalid_port(i)):
            e.set_port(data[offset : offset + 131])
        data[offset + i] = 48
        data[offset + 130] = 48
        assert_equal(e.encoded(), value)
    for i in range(130):
        var bad = String("h:") + String("0") * i + "%390"
        with assert_raises(error=URLError.invalid_port(i + 2)):
            e.set_encoded_authority(bad.as_bytes())
        var full = String("x://") + bad
        with assert_raises(error=URLError.invalid_port(i + 6)):
            _ = URIEditor[w](full.as_bytes())


def test_all_widths() raises:
    comptime for w in [1, 2, 4, 8, 16, 32, 64]:
        _check[w]()


def test_interleaved_fields() raises:
    var e = URIEditor[32]("//h/p?#".as_bytes())
    var user = String()
    var password = String()
    var host = String("h")
    var port = String()
    var present = False
    var x = UInt64(20261230)
    for _ in range(4096):
        x = x * 6364136223846793005 + 1442695040888963407
        var operation = Int(x >> 61)
        var empty = Bool(x & 128)
        if operation == 0:
            user = String() if empty else String("u%3A")
            e.set_encoded_user(user.as_bytes())
            present = True
        elif operation == 1:
            user = String()
            password = String()
            present = False
            e.remove_userinfo()
        elif operation == 2:
            var v = String() if empty else String("p::%40")
            e.set_encoded_password(v.as_bytes())
            password = String(":") + v
            present = True
        elif operation == 3:
            password = String()
            e.remove_password()
        elif operation == 4:
            host = String("EX%41mple") if empty else String("[vA.b:c]")
            e.set_encoded_host(host.as_bytes())
        elif operation == 5:
            host = String()
            e.remove_host()
        elif operation == 6:
            var v = String() if empty else String("00080")
            port = String(":") + v
            e.set_port(v.as_bytes())
        else:
            port = String()
            e.remove_port()
        var info = user + password + ("@" if present else "")
        var encoded = e.encoded()
        assert_equal(encoded, String("//") + info + host + port + "/p?#")
        var v = URIView(encoded.as_bytes(), allow_relative=True)
        assert_equal(v.userinfo.present(), present)
        assert_equal(v.host.encoded, host.as_bytes())
        assert_equal(v.port.present(), Bool(port))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
