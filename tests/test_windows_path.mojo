"""Split platform-independent Windows roots and preserve UTF-8 bytes."""

from std.pathlib import Path
from std.testing import TestSuite, assert_equal, assert_raises, assert_false
from datastructures import WindowsPath, WindowsPathError


def _check(
    text: StringSpan, name: StringSpan, directory: StringSpan, rest: StringSpan
) raises:
    var p = WindowsPath(text)
    assert_equal(String(p), String(text))
    assert_equal(p.root_name(), name)
    assert_equal(p.root_directory(), directory)
    assert_equal(String(p.root_path()), String(name) + directory)
    assert_equal(p.relative_path(), rest)
    assert_equal(p.has_root_directory(), Bool(directory))
    assert_equal(p.is_absolute(), Bool(name) and Bool(directory))
    assert_equal(p.copy(), p)


def test_empty_and_drive_paths() raises:
    _check("", "", "", "")
    _check("C:", "C:", "", "")
    _check("c:file.txt", "c:", "", "file.txt")
    _check("D:\\a/b", "D:", "\\", "a/b")
    _check("e:/\\\\α\\b/", "e:", "/", "α\\b/")
    _check("/log", "", "/", "log")
    _check("\\\\///mixed", "", "\\", "mixed")
    _check("1:/x", "", "", "1:/x")
    _check("α:/x", "", "", "α:/x")
    _check("a_b:c", "", "", "a_b:c")
    _check("PRN:abc", "PRN:", "", "abc")
    _check("CONOUT$:\\a", "CONOUT$:", "\\", "a")
    assert_false(WindowsPath("C:") == WindowsPath("c:"))
    var text = String("relative/β.txt")
    var p = WindowsPath(text)
    var standard = Path(text)
    text = "changed"
    assert_false(String(p) == text)
    assert_equal(String(p), String(standard))


def test_network_and_prefixes() raises:
    _check("//", "//", "", "")
    _check("//host", "//host", "", "")
    _check("//host/", "//host/", "", "")
    _check("//host/share", "//host/share", "", "")
    _check("//host/share///a", "//host/share", "/", "a")
    _check("\\\\host\\share/a", "\\\\host\\share", "/", "a")
    _check("//host//share", "//host/", "/", "share")
    _check("//?/C:/a", "//?/C:", "/", "a")
    _check("//./PIPE/channel", "//./PIPE", "/", "channel")
    _check("//?/uNc/srv/part/x", "//?/uNc/srv/part", "/", "x")
    _check("/??/D:foo", "/??/D:", "", "foo")
    _check("/Global??/unc/s/d/α", "/Global??/unc/s/d", "/", "α")
    _check("//資料/共有\\🌊", "//資料/共有", "\\", "🌊")


def test_generated_roots() raises:
    var separators: List[String] = ["/", "\\"]
    for a in separators:
        for b in separators:
            for c in separators:
                for d in separators:
                    var root = String(a, b, "host", c, "volume")
                    for n in range(1, 70):
                        var text = String(root, d * n, "file")
                        _check(text, root, d, "file")
    for pos in range(66):
        var text = String("a") * pos + "\0" + String("b") * (65 - pos)
        with assert_raises(error=WindowsPathError.embedded_nul):
            _ = WindowsPath(text)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
