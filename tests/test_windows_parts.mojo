"""Check borrowed Windows components at unaligned separator boundaries."""

from std.pathlib import Path
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import WindowsPath


def _check(text: StringSpan, expected: List[String]) raises:
    var p = WindowsPath(text)
    comptime for k in range(7):
        comptime w = 1 << k
        var parts = p.parts[w]()
        for x in expected:
            assert_equal(String(parts.__next__()), x)
        for _ in range(2):
            with assert_raises():
                _ = parts.__next__()


def test_components() raises:
    _check("", [])
    _check("C:", ["C:"])
    _check("C:.", ["C:", "."])
    _check("C:..\\x", ["C:", "..", "x"])
    _check("C:/\\/", ["C:", "/"])
    _check("\\abc///", ["\\", "abc", ""])
    _check("a\\./b//../", ["a", ".", "b", "..", ""])
    _check("//s/d", ["//s/d"])
    _check("//s/d/", ["//s/d", "/"])
    _check("//s/d\\x/資料\\🌊", ["//s/d", "\\", "x", "資料", "🌊"])
    _check("//?/UNC/s/d//../", ["//?/UNC/s/d", "/", "..", ""])


def test_lifetimes_and_stdlib() raises:
    var text = String("one/два/three/四")
    var p = WindowsPath(text)
    var it = p.parts()
    var first = it.__next__()
    var second = it.__next__()
    assert_equal(first, "one")
    assert_equal(second, "два")
    var path = Path(text)
    var expected = path.parts()
    var i = 0
    for part in p.parts[32]():
        assert_equal(part, expected[i])
        i += 1
    assert_equal(i, len(expected))


def test_mixed_runs_and_tails() raises:
    for n in range(130):
        var a = String("a") * (n + 1)
        var b = String("β") * (131 - n)
        var run = String("/\\") * (n + 1)
        _check(String("X:", a, run, b, run), ["X:", a, b, ""])
        var text = String("C:/")
        var parts: List[String] = ["C:", "/"]
        for k in range(n):
            if k:
                text += "/" if k % 2 else "\\"
            text += "m"
            parts.append("m")
        _check(text, parts)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
