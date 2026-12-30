"""Compare every width to root fixtures and an independent name stack."""

from std.os.path import normpath
from std.testing import TestSuite, assert_equal
from datastructures import WindowsPath


def _check(text: StringSpan, expected: StringSpan) raises:
    var p = WindowsPath(text)
    comptime for k in range(7):
        var result = p.lexically_normal[1 << k]()
        assert_equal(String(result), String(expected))
    assert_equal(String(p), String(text))


def test_rooted_and_relative() raises:
    _check("", "")
    _check(".", ".")
    _check("a/..", ".")
    _check("C:.", "C:")
    _check("c:dir/..", "c:")
    _check("d:../x//", "d:..\\x\\")
    _check("D:/a/../..", "D:\\")
    _check("/foo/../../bar", "\\bar")
    _check("Z:/foo/bar/..", "Z:\\foo\\")
    _check("//s/d", "//s/d")
    _check("//s/d/../../a", "//s/d\\a")
    _check("//?/UNC/s/d//.././x", "//?/UNC/s/d\\x")
    _check("///", "\\")
    _check("..//", "..")
    _check("../../..", "..\\..\\..")
    _check("../a/..", "..\\")
    _check("..\\", "..")
    _check("a/././.", "a\\")
    _check("a/b:/x", "a\\b:x")
    _check("a/b:/x/..", "a\\")
    _check("α//β/..\\🌳/.", "α\\🌳\\")
    for n in range(1, 135):
        var a = String("q") * n
        _check(
            String("X:\\", a, "/", String("β") * n, "//.././z/"),
            String("X:\\", a, "\\z\\"),
        )


def test_generated_components() raises:
    var choices: List[String] = ["a", "β", ".", ".."]
    for key in range(1024):
        var names = List[String]()
        var text = String("//srv/share/")
        var trailing = False
        for i in range(5):
            if i:
                text += "/\\/" if (key >> i) & 1 else "\\"
            ref token = choices[(key >> (2 * i)) & 3]
            text += token
            trailing = token == ".." or token == "."
            if token == "..":
                if names:
                    _ = names.pop()
            elif token != ".":
                names.append(token)
        var want = String("//srv/share\\")
        for i in range(len(names)):
            if i:
                want += "\\"
            want += names[i]
        if trailing and names:
            want += "\\"
        _check(text, want)


def test_stdlib_and_long_cancellations() raises:
    var paths: List[String] = [
        "./a",
        "foo//bar",
        "a/../x",
        "../b",
        "p/q/../../r",
        "/a/../../b",
    ]
    for text in paths:
        var native = String(WindowsPath(text).lexically_normal())
        assert_equal(native.replace("\\", "/"), normpath(text))
    var text = (
        String("D:/") + String("sub/") * 12000 + String("../") * 12001 + "tail"
    )
    _check(text, "D:\\tail")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
