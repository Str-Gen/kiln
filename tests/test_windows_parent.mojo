from std.os.path import dirname
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import WindowsPath


def _check(text: StringSpan, want: StringSpan) raises:
    var p = WindowsPath(text)
    comptime for w in [1, 2, 4, 8, 16, 32, 64]:
        var view = p.parent_path[w]()
        assert_equal(String(view), String(want))
        if view.byte_length():
            assert_true(
                view.as_bytes().unsafe_ptr()
                == p.root_path().as_bytes().unsafe_ptr()
            )


def test_roots() raises:
    for root in [
        "",
        "C:",
        "C:/",
        "C:////",
        "//s/d",
        "//s/d///",
        "///",
        "//?/UNC/s/d",
    ]:
        _check(root, root)
    _check("C:abc", "C:")
    _check("C:dir\\foo", "C:dir")
    _check("C:/\\/abc", "C:/")
    _check("a/./..", "a/.")
    _check("//s/d//leaf", "//s/d/")
    _check("a/b///", "a/b")
    _check("...", "")


def test_separators() raises:
    for n in range(130):
        var head = String("dir/") + "λ"
        var raw = head + "/" + String("a") * n + "b"
        _check(raw, dirname(raw))
        _check(head + String("/\\") * (n + 1) + "文", head)
        _check(head + String("/\\") * (n + 1), head)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
