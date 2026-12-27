from std.testing import TestSuite, assert_equal, assert_false, assert_true
from datastructures import PosixPath


def check(text: StringSpan, base: StringSpan, want: StringSpan) raises:
    var p = PosixPath(text)
    var q = PosixPath(base)
    var relative = p.lexically_relative(q)
    if want == "":
        assert_false(Bool(relative))
        assert_equal(p.lexically_proximate(q), p)
    else:
        assert_true(Bool(relative))
        assert_equal(String(relative.value()), String(want))
        assert_equal(p.lexically_proximate(q), relative.value())


def test_relative_positions() raises:
    check("", "", ".")
    check("a", "a", ".")
    check("/a/", "/a", ".")
    check("a/b", "a//b", ".")
    check("a", "b", "../a")
    check("a/b/", "a/c", "../b/")
    check("/a", "/a/b/", "..")
    check("", "a/b", "../..")
    check("/a", "b", "")
    check("a", "/b", "")
    check("a", "../b", "a")
    check("a", "../..", "")
    check("a/c", "a/b/../.", "c")
    check("a/c", "a/..", "")
    check("a/.", "a", ".")
    check("z", "z/./x", "..")
    check("/d/é", "/d/β/γ", "../../é")


def test_reconstruct_clean_paths() raises:
    for base in ["/", "/a", "/a/b", "/γ/tx"]:
        for target in ["/same", "/a/z", "/a/b/leaf", "/γ"]:
            var b = PosixPath(base)
            var t = PosixPath(target)
            var rel = t.lexically_relative(b)
            var joined = b.join(String(rel.value())).lexically_normal()
            # Cancellation at the end can retain a trailing directory marker.
            assert_equal(joined.lexically_relative(t).value(), PosixPath("."))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
