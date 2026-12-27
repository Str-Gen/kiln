from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import PathEditor, PathSegments, percent_decode, URLError


def _roundtrip(p: PathEditor) raises:
    var encoded = p.encoded()
    var reread = PathEditor(encoded.as_bytes())
    assert_equal(len(p), len(reread))
    assert_equal(reread.is_absolute(), p.is_absolute())
    for i in range(len(p)):
        assert_equal(p.segment(i), reread.segment(i))
    assert_equal(encoded, reread.encoded())


def test_segments() raises:
    var p = PathEditor("a/%2f/".as_bytes())
    assert_equal(len(p), 3)
    p.replace(0, "r:s".as_bytes())
    p.append("a/b?c#% ".as_bytes())
    assert_equal(p.encoded(), "r%3As/%2f//a%2Fb%3Fc%23%25%20")
    _roundtrip(p)
    var cp = p.copy()
    cp.append_encoded("%3a%3B".as_bytes())
    cp.replace_encoded(0, "a:b".as_bytes())
    assert_equal(cp.encoded(), "a%3Ab/%2f//a%2Fb%3Fc%23%25%20/%3a%3B")
    assert_equal(len(p), 4)
    var a = PathEditor("/".as_bytes())
    assert_true(a.is_absolute())
    a.append("".as_bytes())
    assert_equal(a.encoded(), "/./")
    a.append("x:y".as_bytes())
    assert_equal(a.encoded(), "/.//x:y")
    _roundtrip(a)
    a.erase(0)
    assert_equal(a.encoded(), "/x:y")
    a.erase(0)
    assert_equal(a.encoded(), "/")


def test_delimiters_and_arbitrary_bytes() raises:
    var b = List[UInt8]()
    var p = PathEditor()
    for i in range(256):
        b.append(UInt8(i))
        p.append(b)
        assert_equal(p.segment(i), b)
    var raw = p.encoded()
    var i = 0
    for part in PathSegments(raw.as_bytes()):
        assert_equal(percent_decode(part.encoded), p.segment(i))
        i += 1
    assert_equal(i, 256)
    for base in ["", "/"]:
        for first in ["", ".", "..", "/", "z:x", "%2e"]:
            var tmp = PathEditor(base.as_bytes())
            tmp.append(first.as_bytes())
            _roundtrip(tmp)
            for more in ["", "x:y", ".", "..", "a/b"]:
                tmp.append(more.as_bytes())
                _roundtrip(tmp)
            while len(tmp):
                tmp.erase(0)
                _roundtrip(tmp)


def test_invalid() raises:
    for bad in ["?a", "x#", "%", "%!!", "a/ b"]:
        with assert_raises():
            _ = PathEditor(bad.as_bytes())
    var p = PathEditor("ab/c".as_bytes())
    for bad in ["x/y", "#", "%", "??"]:
        with assert_raises():
            p.replace_encoded(1, bad.as_bytes())
        with assert_raises():
            p.append_encoded(bad.as_bytes())
    var failed = False
    try:
        p.replace_encoded(2, "%".as_bytes())
    except e:
        assert_equal(e, URLError.invalid_index(2))
        failed = True
    assert_true(failed)
    with assert_raises():
        p.erase(-1)
    with assert_raises():
        _ = p.segment(2)
    assert_equal(p.encoded(), "ab/c")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
