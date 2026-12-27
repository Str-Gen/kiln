from std.testing import TestSuite, assert_equal, assert_raises
from std.pathlib import Path
from datastructures import PosixPath, PosixPathError


def test_join_rules() raises:
    for s in ["", "p", "/", "/x/", "p/.", "a///b", "../."]:
        var p = PosixPath(s)
        assert_equal(String(p.join("/reset")), "/reset")
        assert_equal(String(p), s)
    assert_equal(String(PosixPath("").join("a")), "a")
    assert_equal(String(PosixPath("a").join("")), "a/")
    assert_equal(String(PosixPath("a//").join("")), "a//")
    assert_equal(String(PosixPath("a").join("../b")), "a/../b")
    assert_equal(String(PosixPath("/é/").join("λ")), "/é/λ")
    assert_equal(
        String(PosixPath("a/b").join("c")), String(Path("a/b").joinpath("c"))
    )


def test_replace_parts() raises:
    var a = PosixPath("a//.name")
    assert_equal(String(a.replace_filename("x")), "a//x")
    assert_equal(String(a.replace_filename("/q")), "/q")
    assert_equal(String(a.replace_filename("")), "a//")
    assert_equal(String(a.replace_extension("b")), "a//.name.b")
    assert_equal(String(a.replace_extension(".b")), "a//.name.b")
    assert_equal(String(PosixPath("a/b.c.d").replace_extension()), "a/b.c")
    assert_equal(String(PosixPath("a/").replace_extension(".txt")), "a/.txt")
    assert_equal(String(PosixPath("a/.").replace_extension("x")), "a/..x")
    assert_equal(String(a), "a//.name")


def test_invalid_edits() raises:
    var p = PosixPath("r")
    with assert_raises[PosixPathError]():
        _ = p.join("/x\x00")
    with assert_raises[PosixPathError]():
        _ = p.replace_extension("x\x00")
    with assert_raises[PosixPathError]():
        _ = p.replace_filename("x\x00")
    assert_equal(String(p), "r")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
