from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from std.pathlib import Path
from datastructures import PosixPath, PosixPathError


def check(
    text: StringSpan,
    parts: List[String],
    parent: StringSpan,
    name: StringSpan,
    stem: StringSpan,
    extension: StringSpan,
) raises:
    var p = PosixPath(text)
    assert_equal(String(p), String(text))
    assert_equal(String(p.parent_path()), String(parent))
    assert_equal(p.filename(), name)
    assert_equal(p.stem(), stem)
    assert_equal(p.extension(), extension)
    var actual = p.parts()
    assert_equal(len(actual), len(parts))
    for i in range(len(parts)):
        assert_equal(String(actual[i]), parts[i])


def test_splitting_and_suffixes() raises:
    check("", [], "", "", "", "")
    check("/", ["/"], "/", "", "", "")
    check("///", ["/"], "///", "", "", "")
    check("a", ["a"], "", "a", "a", "")
    check("/a", ["/", "a"], "/", "a", "a", "")
    check("a//b//", ["a", "b", ""], "a//b", "", "", "")
    check("a//b", ["a", "b"], "a", "b", "b", "")
    check("//net/share", ["/", "net", "share"], "//net", "share", "share", "")
    check("/./..", ["/", ".", ".."], "/.", "..", "..", "")
    check("x/.", ["x", "."], "x", ".", ".", "")
    check("...", ["..."], "", "...", "..", ".")
    check(".name", [".name"], "", ".name", ".name", "")
    check("é/.α.β", ["é", ".α.β"], "é", ".α.β", ".α", ".β")
    check(
        "x/archive.tar.gz",
        ["x", "archive.tar.gz"],
        "x",
        "archive.tar.gz",
        "archive.tar",
        ".gz",
    )


def test_owned_input_and_stdlib() raises:
    var text = String("dir/file.txt")
    var p = PosixPath(text)
    text = "other"
    assert_true(String(p) != text)
    assert_equal(String(p), "dir/file.txt")
    assert_false(p.is_absolute())
    assert_true(PosixPath("//").is_absolute())
    assert_true(p != PosixPath("dir//file.txt"))
    var standard = Path("dir/file.txt")
    assert_equal(String(p.filename()), standard.name())
    assert_equal(String(p.extension()), standard.suffix())
    var slices = standard.parts()
    var pieces = p.parts()
    for i in range(len(pieces)):
        assert_equal(String(pieces[i]), String(slices[i]))
    with assert_raises[PosixPathError]():
        _ = PosixPath("a\x00b")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
