"""Read one borrowed preorder range before resolving the add destination."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import json_copy, JSONPointerError, JSONTransferError
from json_edit_model import document, check, render


def test_all_index_pairs() raises:
    var items = List[String]()
    for n in range(1, 15):
        items.append(String('{"x":[') + String(n) + ",null]}")
        var text = String("[") + StringSpan(",").join(items) + "]"
        var doc = document(text)
        for i in range(n):
            var source = String("/") + String(i)
            for j in range(n + 2):
                var want = items.copy()
                var value = items[i].copy()
                want.insert(min(j, n), value^)
                var path = String("/-") if j > n else String("/") + String(j)
                var result = json_copy(doc, source, path)
                check(result, String("[") + StringSpan(",").join(want) + "]")
        assert_equal(render(doc), text)


def test_overlapping_paths() raises:
    var s = String('{"a/b":{"x~":[1e+2],"z":3},"other":false}')
    var doc = document(s)
    check(json_copy(doc, "", ""), s)
    check(json_copy(doc, "/a~1b", ""), '{"x~":[1e+2],"z":3}')
    check(json_copy(doc, "/a~1b/x~0", "/a~1b"), '{"a/b":[1e+2],"other":false}')
    check(json_copy(doc, "/a~1b", "/a~1b"), s)
    check(
        json_copy(doc, "/a~1b", "/a~1b/x~0/-"),
        '{"a/b":{"x~":[1e+2,{"x~":[1e+2],"z":3}],"z":3},"other":false}',
    )
    check(
        json_copy(doc, "", "/other"),
        String('{"a/b":{"x~":[1e+2],"z":3},"other":') + s + "}",
    )
    check(
        json_copy(doc, "/a~1b/x~0/0", "/"),
        '{"a/b":{"x~":[1e+2],"z":3},"other":false,"":1e+2}',
    )
    assert_equal(render(doc), s)


def test_failures_preserve_source() raises:
    var s = String('{"x":0,"x":1,"a":[2]}')
    var doc = document(s)
    for source, target, err in [
        (
            String("/x"),
            String("/~"),
            JSONTransferError.source(JSONPointerError.ambiguous_key(1)),
        ),
        (
            String("/a/-"),
            String("/"),
            JSONTransferError.source(JSONPointerError.past_end(3)),
        ),
        (
            String("/bad"),
            String(""),
            JSONTransferError.source(JSONPointerError.missing_key(1)),
        ),
        (
            String("/a"),
            String("/x"),
            JSONTransferError.target(JSONPointerError.ambiguous_key(1)),
        ),
        (
            String(""),
            String("/a/2"),
            JSONTransferError.target(JSONPointerError.index_out_of_range(3)),
        ),
        (
            String("/a/0"),
            String("/a/0/0"),
            JSONTransferError.target(JSONPointerError.scalar(5)),
        ),
    ]:
        with assert_raises(error=err):
            _ = json_copy(doc, source, target)
        assert_equal(render(doc), s)


def test_deep_detached_copy() raises:
    var body = String("[") * 2048 + "42" + String("]") * 2048
    var text = String('{"source":') + body + "}"
    var root = json_copy(document(text), "/source", "")
    check(root, body)
    var duplicate = json_copy(document(text), "/source", "/second")
    check(duplicate, String('{"source":') + body + ',"second":' + body + "}")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
