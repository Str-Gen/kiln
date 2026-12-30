"""Path guards, byte encoding, grouped validation and failure rollback."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    URIEditor,
    URIView,
    URLError,
    PathEditor,
    percent_decode,
)


def test_contexts() raises:
    for root in [String(""), "x:", "//", "//h", "x://u@h:99"]:
        var scheme = root.startswith("x:")
        var auth = Bool(root.find("//"))
        var suffix = String("?x=/#?%23")
        var uri = URIEditor((root + "/old" + suffix).as_bytes())
        for data in [
            String(""),
            "/",
            "//",
            "///",
            "a",
            "a:b:c/d:e",
            "../a:b",
            "./ab",
            "%2f%3a:x",
            "/:////",
            "//p/q:",
            ":/",
        ]:
            uri.set_encoded_path(data.as_bytes())
            var path = data.copy()
            if auth and data and not data.startswith("/"):
                path = String("/") + data
            elif not auth and data.startswith("//"):
                path = String("/.") + data
            elif not auth and not scheme:
                var parts = data.split("/")
                var first = String(parts[0])
                path = first.replace(":", "%3A") + String(
                    unsafe_from_utf8=data.as_bytes()[first.byte_length() :]
                )
            var result = uri.encoded()
            assert_equal(result, root + path + suffix)
            var roundtrip = URIView(result.as_bytes(), allow_relative=True)
            assert_equal(roundtrip.path.encoded, path.as_bytes())
            assert_equal(roundtrip.authority.present(), auth)
            assert_equal(roundtrip.scheme.present(), scheme)
            assert_equal(len(uri), result.byte_length())


def test_all_octets_and_segments() raises:
    var raw = List[UInt8]()
    for i in range(256):
        raw.append(UInt8(i))
    var uri = URIEditor("x:/old?#".as_bytes())
    uri.set_path(raw)
    var output = uri.encoded()
    var parsed = URIView(output.as_bytes())
    assert_equal(percent_decode(parsed.path.encoded), raw)
    assert_equal(parsed.query.present(), True)
    assert_equal(parsed.fragment.present(), True)
    uri.set_path("a/b?# %2F".as_bytes())
    assert_equal(uri.encoded(), String("x:a/b%3F%23%20%252F?#"))
    var segments = PathEditor()
    segments.append("a/b".as_bytes())
    segments.append("c?d".as_bytes())
    var encoded = segments.encoded()
    uri.set_encoded_path(encoded.as_bytes())
    assert_equal(uri.encoded(), String("x:a%2Fb/c%3Fd?#"))
    uri.set_path("".as_bytes())
    assert_equal(uri.encoded(), String("x:?#"))


def _lanes[w: Int]() raises:
    var uri = URIEditor[w]("x://h/path?x#f".as_bytes())
    for i in range(140):
        var padded = String("!") + String("p") * i + "%2f:x///!"
        var bytes = padded.as_bytes()
        uri.set_encoded_path(bytes[1 : len(bytes) - 1])
        var before = uri.encoded()
        assert_equal(
            before, String("x://h/") + String("p") * i + "%2f:x///?x#f"
        )
        for tail in ["?", "#", "[", " ", "]", "π"]:
            var bad = String("p") * i + tail
            with assert_raises(error=URLError.invalid_character(i)):
                uri.set_encoded_path(bad.as_bytes())
            assert_equal(uri.encoded(), before)
        var broken = String("p") * i + "%2"
        with assert_raises(error=URLError.incomplete_escape(i)):
            uri.set_encoded_path(broken.as_bytes())
        assert_equal(uri.encoded(), before)


def test_scans_and_rollback() raises:
    comptime for w in [1, 2, 4, 8, 16, 32, 64]:
        _lanes[w]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
