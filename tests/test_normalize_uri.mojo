from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    normalize_uri,
    URLError,
    URIView,
    QueryPairs,
    PathSegments,
    QueryEditor,
    PathEditor,
)


def _check(raw: StringSpan, expected: StringSpan) raises:
    var saved = String("!") + raw + "!"
    var bytes = saved.as_bytes()
    var shifted = bytes[1 : len(bytes) - 1]
    comptime for w in [1, 2, 4, 8, 16, 32, 64]:
        var out = normalize_uri[w](shifted)
        assert_equal(out, String(expected))
        assert_equal(normalize_uri[w](out.as_bytes()), out)
        _ = URIView(out.as_bytes(), allow_relative=True)


def test_normalization() raises:
    _check("", "")
    _check("?#", "?#")
    _check(
        "//User:PaSS@%41.B%2fC:/%7E/%2E/../a%3Ab?x=%26%3d#%7e",
        "//User:PaSS@a.b%2Fc:/a%3Ab?x=%26%3D#~",
    )
    _check("XX+ABC:Ab/%2e%2E/%7a/%2b", "xx+abc:z/%2B")
    _check("HTTP://[2001:DB8::A]:080/?#", "http://[2001:db8::a]:080/?#")
    _check("http://[vA.XB:A]/", "http://[va.xb:a]/")
    _check("h://@:/a/b/./c/../.././d/", "h://@:/a/d/")
    _check("a/../b:c", "b%3Ac")
    _check("./a:b:c%3ad", "a%3Ab%3Ac%3Ad")
    _check("x:/a/..//b", "x:/.//b")
    _check("a/..//b", ".//b")
    _check("a//b/../..", "a/")
    _check("//h/a/..//b", "//h//b")
    _check("../../a/..", "../../")
    _check("/a/../../b/.", "/../b/")
    _check("a/../", "")
    _check("?a=%3b;%23#A?%2f", "?a=%3B;%23#A?%2F")
    _check("file:///a/b/../", "file:///a/")
    _check("x://%31%32%37.0.0.1", "x://127.0.0.1")


def test_octets_and_groups() raises:
    var all = String()
    var wanted = String()
    var letters = StringSpan(
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
    )
    for i in range(256):
        var escaped = String("%")
        if i < 16:
            escaped.write("0")
        escaped.write(hex(i, prefix=""))
        all.write(escaped)
        var plain = String(chr(i))
        if i < 128 and letters.find(plain):
            wanted.write(plain)
        else:
            wanted.write(escaped.upper())
    _check(all, wanted)
    var s = String()
    for _ in range(135):
        _check(
            String("ScH://") + s + "XY/%41" + s + "%ab",
            String("sch://") + s.lower() + "xy/A" + s + "%AB",
        )
        s.write("Z")


def test_invalid_and_relative() raises:
    for s in [
        "1:a",
        ":z",
        "a[b]",
        "x:?x y",
        "a#bad#bad",
        "%",
        "%x",
        "./#%00%",
        "//u@x@h",
        "//[:::",
        "//h:b",
    ]:
        with assert_raises():
            _ = normalize_uri[8](s.as_bytes())
    with assert_raises():
        _ = URIView("a/b".as_bytes())
    var v = URIView("//?x#".as_bytes(), allow_relative=True)
    assert_true(
        not v.scheme.present() and v.authority.present() and v.host.present()
    )
    assert_equal(v.path.start, 2)
    assert_equal(v.query.start, 3)
    assert_true(v.fragment.present())
    var failed = False
    try:
        _ = normalize_uri("a/b?c%0!#x".as_bytes())
    except e:
        assert_equal(e, URLError.invalid_escape(7))
        failed = True
    assert_true(failed)


def test_idempotence_four_segments() raises:
    var parts: List[String] = [".", "..", "%2E.", "", "p", "x:y", "%2f"]
    for i in range(2401):
        var path = String("./")
        var state = i
        for j in range(4):
            if j:
                path.write("/")
            path.write(parts[state % 7])
            state //= 7
        var once = normalize_uri(path.as_bytes())
        assert_equal(normalize_uri[8](once.as_bytes()), once)
        var checked = URIView(once.as_bytes(), allow_relative=True)
        assert_true(
            not checked.authority.present() and not checked.scheme.present()
        )


def _scan[
    w: Int, q: Bool
](data: ImmSpan[UInt8, _]) -> Tuple[Int, Optional[URLError]]:
    try:
        comptime if q:
            return len(QueryPairs[data.origin, w](data)), None
        else:
            return len(PathSegments[data.origin, w](data)), None
    except e:
        return -1, e


def test_vector_error_precedence() raises:
    # Each possible byte, alone and in an escape near a group boundary.
    var raw = List[UInt8](length=135, fill=97)
    for i in range(7, 128, 8):
        raw[i] = 38
    for pos in [1, 2, 3, 7, 8, 13, 15, 16, 31, 32, 63, 64, 65, 125, 126, 127]:
        var saved = raw[pos]
        var after = raw[pos + 1]
        var last = raw[pos + 2]
        for c in range(256):
            for form in range(3):
                raw[pos] = 37 if form == 1 else UInt8(c)
                raw[pos + 1] = UInt8(c) if form == 1 else UInt8(
                    37 if form == 0 else 52
                )
                raw[pos + 2] = 120 if form == 0 else 49
                var part = ImmSpan(raw)[1:132]
                comptime for q in [False, True]:
                    var (count, error) = _scan[1, q](part)
                    comptime for w in [2, 4, 8, 16, 32, 64]:
                        var (n, err) = _scan[w, q](part)
                        assert_equal(n, count)
                        assert_equal(Bool(error), Bool(err))
                        if n < 0:
                            assert_equal(err.value(), error.value())
        raw[pos] = saved
        raw[pos + 1] = after
        raw[pos + 2] = last
    var x = String()
    for _ in range(130):
        x.write("a%2F&/k?=")
    comptime for w in [1, 2, 4, 8, 16, 32, 64]:
        var e = QueryEditor[w](x.as_bytes())
        assert_equal(e.encoded(), x)
        with assert_raises():
            _ = PathEditor[w](x.as_bytes())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
