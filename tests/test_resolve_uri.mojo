from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import URIView, resolve_uri, URLError


def _check(
    base: StringSpan,
    item: StringSpan,
    expected: StringSpan,
    *,
    strict: Bool = False,
) raises:
    var result = resolve_uri(base.as_bytes(), item.as_bytes(), strict=strict)
    assert_equal(result, String(expected))
    _ = URIView(result.as_bytes())


def test_paths_and_markers() raises:
    var base = String("http://host/books/2025/index?old#top")
    for strict in [False, True]:
        _check(base, "", "http://host/books/2025/index?old", strict=strict)
        _check(base, "?", "http://host/books/2025/index?", strict=strict)
        _check(base, "#", "http://host/books/2025/index?old#", strict=strict)
        _check(base, "?#", "http://host/books/2025/index?#", strict=strict)
        _check(
            base, "../img/./tile", "http://host/books/img/tile", strict=strict
        )
        _check(base, "//staff@cdn:/", "http://staff@cdn:/", strict=strict)
        _check(base, "//", "http://", strict=strict)
        _check(base, "//cdn?q#", "http://cdn?q#", strict=strict)
        _check(base, "https://other/a/../b?", "https://other/b?", strict=strict)
        _check(base, "/img", "http://host/img", strict=strict)
        _check(
            base,
            "theme?./../c#../x",
            "http://host/books/2025/theme?./../c#../x",
            strict=strict,
        )
        _check(base, "..", "http://host/books/", strict=strict)
        _check(base, ".", "http://host/books/2025/", strict=strict)
        _check("x://h", "a", "x://h/a", strict=strict)
        _check("x:book", "c", "x:c", strict=strict)
        _check("x:/b", "a/..//host", "x:/.//host", strict=strict)


def test_resolution_rules() raises:
    var base = String("s://h/a/b?old")
    _check(base, "s:sub", "s://h/a/sub")
    _check(base, "s:sub", "s:sub", strict=True)
    _check(base, "../../sub", "s://h/../sub")
    _check(base, "../../sub", "s://h/sub", strict=True)
    _check(base, "%2e%2E/%7e%2f", "s://h/%7e%2f")
    _check(base, "%2e%2E/%7e%2f", "s://h/a/%2e%2E/%7e%2f", strict=True)
    _check("s://h/a/./b", "#new", "s://h/a/b#new")
    _check("s://h/a/./b", "#new", "s://h/a/./b#new", strict=True)
    _check(base, "other:a/../x", "other:/x", strict=True)


def test_inheritance_grid_and_failures() raises:
    for auth in ["//h", "//", "", "//u:p@h:80"]:
        for q in ["?old", "?", ""]:
            var base = String("v:") + auth + "/b/c" + q + "#old"
            for frag in ["", "#", "#x"]:
                for nq in ["", "?", "?y", "?q/../"]:
                    var item = String(nq) + frag
                    var suffix = String(q if not nq else nq) + frag
                    _check(base, item, String("v:") + auth + "/b/c" + suffix)
                    _check(
                        base,
                        String("x") + item,
                        String("v:") + auth + "/b/x" + item,
                    )
    for bad in ["%", "//[::", "1:x", "a b", "x#x#", "?q=%4z"]:
        with assert_raises():
            _ = resolve_uri("http://h/".as_bytes(), bad.as_bytes())
    var caught = False
    try:
        _ = resolve_uri("relative".as_bytes(), "%".as_bytes())
    except e:
        assert_equal(e, URLError.invalid_scheme(8))
        caught = True
    assert_true(caught)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
