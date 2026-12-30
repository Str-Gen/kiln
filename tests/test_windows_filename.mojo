from std.pathlib import Path
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import WindowsPath


def test_roots() raises:
    for s in [
        "",
        "/",
        "C:",
        "C:/",
        "C:///",
        "//host/share",
        "//host/share/",
        "D:log/",
        "x\\",
    ]:
        var p = WindowsPath(s)
        assert_equal(String(p.filename()), String(""))
    for a in ["", "C:", "D:/", "//s/d/", "//?/C:/", "a/b\\", "././"]:
        for name in [".", "..", "...", "a.b", "文.α", ".file", "a:b.c"]:
            var p = WindowsPath(a + name)
            if a == "" and name == "a:b.c":
                assert_equal(String(p.filename()), String("b.c"))
            else:
                assert_equal(String(p.filename()), name)


def test_alignment() raises:
    for n in range(132):
        var name = String("n") * n + "π.txt"
        var raw = String("x/y/") + name
        var p = WindowsPath(raw)
        assert_equal(String(p.filename()), Path(raw).name())
        var bytes = p.relative_path().as_bytes()
        comptime for w in [1, 2, 4, 8, 16, 32, 64]:
            var got = p.filename[w]()
            assert_true(got.as_bytes().unsafe_ptr() == bytes[4:].unsafe_ptr())
            assert_equal(String(got), name)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
