from std.pathlib import Path
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import WindowsPath


def _check(text: StringSpan, a: StringSpan, b: StringSpan) raises:
    var p = WindowsPath(text)
    var data = p.filename().as_bytes()
    comptime for w in [1, 2, 4, 8, 16, 32, 64]:
        var stem = p.stem[w]()
        var ext = p.extension[w]()
        assert_equal(String(stem), String(a))
        assert_equal(String(ext), String(b))
        assert_true(stem.as_bytes().unsafe_ptr() == data.unsafe_ptr())
        assert_true(
            ext.as_bytes().unsafe_ptr() == data[a.byte_length() :].unsafe_ptr()
        )


def test_dots() raises:
    for root in ["", "C:", "C:/", "x.y\\", "//s/d/"]:
        for name in ["", ".", "..", ".log", "a", "λ"]:
            _check(root + name, name, "")
        _check(root + "...", "..", ".")
        _check(root + "a.", "a", ".")
        _check(root + ".a.b", ".a", ".b")
        _check(root + "a..txt", "a.", ".txt")
    _check("//host/share.txt", "", "")
    _check("a.b\\dir/", "", "")


def test_utf8() raises:
    for n in range(131):
        var a = String("λ") + String("p") * n
        var b = String(".") + String("x") * (130 - n) + "文"
        var raw = String("dir.x/") + a + b
        _check(raw, a, b)
        assert_equal(Path(raw).suffix(), b)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
