"""Root replacement, relative names, empty pieces and self-borrows."""

from std.pathlib import Path
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import WindowsPath, WindowsPathError


def _check(left: StringSpan, right: StringSpan, want: StringSpan) raises:
    var p = WindowsPath(left)
    var combined = p.join(right)
    assert_equal(String(combined), String(want))
    var expected = WindowsPath(want)
    assert_equal(combined.root_name(), expected.root_name())
    assert_equal(combined.relative_path(), expected.relative_path())
    assert_equal(String(p), String(left))


def test_root_selection() raises:
    _check("D:/db", "D:logs", "D:/db\\logs")
    _check("D:/db", "d:logs", "d:logs")
    _check("D:/db", "D:/x", "D:/x")
    _check("D:/db", "\\\\srv\\drive", "\\\\srv\\drive")
    _check("D:/db", "\\leaf", "D:\\leaf")
    _check("D:folder", "/a", "D:/a")
    _check("D:", "D:log", "D:log")
    _check("D:", "a", "D:a")
    _check("D:/a", "D:", "D:/a\\")
    _check("D:/a", "C:", "C:")
    _check("//s/d/dir", "/x", "//s/d/x")
    _check("//s/d/dir", "//s/d", "//s/d/dir\\")
    _check("//s", "d", "//s\\d")
    _check("//s/", "d", "//s/d")
    _check("//s/d", "a", "//s/d\\a")
    _check("//s/d/a", "//s/d/b", "//s/d/b")
    _check("//?/C:/x", "/y", "//?/C:/y")


def test_empty_and_relative() raises:
    _check("", "", "")
    _check("x", "", "x\\")
    _check("D:", "", "D:")
    _check("//s/d", "", "//s/d")
    _check("///", "", "///")
    _check("x:", ".", "x:.")
    _check("abc:", "..", "abc:..")
    _check("a/b:", "x", "a/b:x")
    _check("a/b:", "", "a/b:\\")
    _check("", "abc", "abc")
    _check("abc//", "./x", "abc//./x")
    _check("a/.", "../b", "a/.\\../b")
    var p = WindowsPath("x:Δ/data")
    var result = p.join(p.relative_path())
    p = WindowsPath("other")
    assert_equal(String(result), "x:Δ/data\\Δ/data")
    with assert_raises(error=WindowsPathError.embedded_nul):
        _ = p.join("D:/ok\0hidden")
    assert_equal(String(p), "other")


def test_join_matrix() raises:
    var roots: List[String] = ["A:", "Z:", "a:", "NUL:"]
    for drive in roots:
        for other in roots:
            var prefix = drive + "folder"
            for size in range(1, 67):
                var file = String("Ω") * size
                var suffix = other + file
                var want = (
                    prefix + "\\" + file if drive == other else suffix.copy()
                )
                _check(prefix, suffix, want)
                _check(prefix, other + "/" + file, other + "/" + file)
    var path = Path("x/y")
    var joined = String(WindowsPath("x/y").join("z"))
    assert_equal(joined.replace("\\", "/"), String(path / "z"))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
