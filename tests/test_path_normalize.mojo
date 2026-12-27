from std.testing import TestSuite, assert_equal
from std.os.path import normpath
from datastructures import PosixPath


def check(text: StringSpan, expected: StringSpan) raises:
    var path = PosixPath(text)
    var normal = path.lexically_normal()
    assert_equal(String(normal), String(expected))
    assert_equal(normal.lexically_normal(), normal)
    assert_equal(String(path), String(text))


def test_root_dot_and_parent() raises:
    check("", "")
    check(".", ".")
    check("././", ".")
    check(".///a/../", ".")
    check("a/../../..", "../..")
    check("../a/..", "..")
    check("../../a/../", "../..")
    check("../../b/.", "../../b/")
    check("foo/..bar/a.b", "foo/..bar/a.b")
    check("/../..", "/")
    check("foo/../bar/./x/..", "bar/")
    check("dir/.", "dir/")
    check("//host//α///β/.././", "/host/α/")
    check("a/../.hidden", ".hidden")
    check("..//", "..")
    check("..//./", "..")
    check("x/../../a//b/..", "../a/")


def test_exhaustive_idempotence_and_stdlib() raises:
    for s in ["a/b/c", "/a/../b", "./x/y/./λ", "../a/../z", "a//./b"]:
        assert_equal(String(PosixPath(s).lexically_normal()), normpath(s))
    var alphabet: List[String] = ["", "a", "b", ".", ".."]
    for i in range(3125):
        var s = String()
        var x = i
        for k in range(5):
            if k:
                s += "/"
            s += alphabet[x % 5]
            x //= 5
        var p = PosixPath(s)
        var a = p.lexically_normal()
        assert_equal(a.lexically_normal(), a)
        assert_equal(a.is_absolute(), p.is_absolute())


def test_large_cancellation() raises:
    check("dir/" * 4096 + "../" * 4096, ".")
    check("/" + "../" * 4096 + "end", "/end")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
