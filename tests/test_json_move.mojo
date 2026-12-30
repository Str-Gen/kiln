"""Relocate subtrees using the destination indices of the shortened document."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import json_move, JSONPointerError, JSONTransferError
from json_edit_model import document, check, render


def test_all_index_pairs() raises:
    var items = List[String]()
    for n in range(1, 21):
        items.append(String('{"x":') + String(n) + "}")
        var text = String("[") + StringSpan(",").join(items) + "]"
        var doc = document(text)
        for i in range(n):
            var source = String("/") + String(i)
            for j in range(n + 1):
                var want = items.copy()
                var value = want.pop(i)
                want.insert(min(j, n - 1), value^)
                var path = String("/-") if j == n else String("/") + String(j)
                var result = json_move(doc, source, path)
                check(result, String("[") + StringSpan(",").join(want) + "]")
            with assert_raises(
                error=JSONTransferError.target(
                    JSONPointerError.index_out_of_range(1)
                )
            ):
                _ = json_move(doc, source, String("/") + String(n))
        assert_equal(render(doc), text)


def test_post_removal_and_roots() raises:
    var s = String('[{"x":1},{"x":2},{"x":3}]')
    var doc = document(s)
    check(json_move(doc, "/0", "/1/y"), '[{"x":2},{"x":3,"y":{"x":1}}]')
    check(json_move(doc, "/0/x", "/0"), '[1,{},{"x":2},{"x":3}]')
    check(json_move(doc, "/2", ""), '{"x":3}')
    check(json_move(doc, "", ""), s)
    check(json_move(doc, "/0", "/0"), s)
    assert_equal(render(doc), s)


def test_key_boundaries() raises:
    var s = String('{"a":1,"ab":2,"a/b":{"x~":3},"":false}')
    var doc = document(s)
    check(json_move(doc, "/a", "/ab"), '{"ab":1,"a/b":{"x~":3},"":false}')
    check(json_move(doc, "/a", "/a~1b/x~0"), '{"ab":2,"a/b":{"x~":1},"":false}')
    check(
        json_move(doc, "/a~1b/x~0", "/a~1b"), '{"a":1,"ab":2,"a/b":3,"":false}'
    )
    check(
        json_move(doc, "/", "/a~1b/"), '{"a":1,"ab":2,"a/b":{"x~":3,"":false}}'
    )
    check(json_move(doc, "/ab", "/ab"), s)
    check(json_move(doc, "/a", "/-"), '{"ab":2,"a/b":{"x~":3},"":false,"-":1}')
    assert_equal(render(doc), s)


def test_rejections() raises:
    var s = String('{"a":[1,2],"x":1,"x":2,"":false}')
    var doc = document(s)
    for source, target, err in [
        (String(""), String("/a"), JSONTransferError.descendant()),
        (String("/a"), String("/a/0"), JSONTransferError.descendant()),
        (String("/a/0"), String("/a/0/"), JSONTransferError.descendant()),
        (String("/"), String("//"), JSONTransferError.descendant()),
        (
            String("/a"),
            String("/a/~"),
            JSONTransferError.target(JSONPointerError.invalid_escape(3)),
        ),
        (
            String("/a/-"),
            String("/a/-"),
            JSONTransferError.source(JSONPointerError.past_end(3)),
        ),
        (
            String("/a/0"),
            String("/a/1/0"),
            JSONTransferError.target(JSONPointerError.index_out_of_range(3)),
        ),
        (
            String("/x"),
            String("/x"),
            JSONTransferError.source(JSONPointerError.ambiguous_key(1)),
        ),
        (
            String("/a/0"),
            String("/x"),
            JSONTransferError.target(JSONPointerError.ambiguous_key(1)),
        ),
        (
            String("/missing"),
            String("/~"),
            JSONTransferError.source(JSONPointerError.missing_key(1)),
        ),
    ]:
        with assert_raises(error=err):
            _ = json_move(doc, source, target)
        assert_equal(render(doc), s)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
