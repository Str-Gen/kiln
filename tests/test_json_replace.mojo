"""Pointers select one complete subtree without changing the source."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import json_replace, json_pointer, JSONSerializer
from json_edit_model import document, check, render


def test_each_slot_and_root() raises:
    var original = String(
        '{"a/b":[[],{"z":[1,2]},true,null],"~":[-0,1.30e+20]}'
    )
    var doc = document(original)
    var old = JSONSerializer(doc)
    for x in [
        "0",
        "null",
        "[]",
        "{}",
        "-1.000e-9999",
        '{"b":[1,{"c":false},3]}',
        '"☀"',
    ]:
        var value = document(x)
        check(json_replace(doc, "", value), x)
        check(
            json_replace(doc, "/a~1b/1", value),
            String('{"a/b":[[],') + x + ',true,null],"~":[-0,1.30e+20]}',
        )
        check(
            json_replace(doc, "/~0", value),
            String('{"a/b":[[],{"z":[1,2]},true,null],"~":') + x + "}",
        )
        check(doc, original)
        check(value, x)
    var bytes = List[UInt8](length=512, fill=0)
    var n = old.write(bytes)
    assert_equal(String(from_utf8=Span(bytes)[:n]), original)


def test_independent_array_model() raises:
    var vals: List[String] = [
        "0",
        "true",
        "null",
        "{}",
        "[]",
        '{"k":[5,7]}',
        '"text"',
    ]
    var doc = document(String("[") + StringSpan(",").join(vals) + "]")
    for i in range(len(vals)):
        for v in vals:
            var expected = vals.copy()
            expected[i] = v.copy()
            var result = json_replace(doc, String("/") + String(i), document(v))
            check(result, String("[") + StringSpan(",").join(expected) + "]")
    check(
        json_replace(doc, "/0", doc),
        String("[") + render(doc) + ',true,null,{},[],{"k":[5,7]},"text"]',
    )


def test_duplicates_escapes_and_errors() raises:
    var doc = document('{"k":true,"\\u006b":1,"":[0],"z":3}')
    var value = document('{"v":1,"v":2}')
    check(
        json_replace(doc, "//0", value),
        '{"k":true,"k":1,"":[{"v":1,"v":2}],"z":3}',
    )
    var before = render(doc)
    for bad in [
        "?",
        "/gone",
        "/k",
        "/missing/~4",
        "//-",
        "//01",
        "//1",
        "/z/x",
        "//18446744073709551616",
    ]:
        try:
            _ = json_pointer(doc, bad)
        except e:
            with assert_raises(error=e):
                _ = json_replace(doc, bad, value)
            assert_equal(render(doc), before)
            continue
        raise Error("bad pointer accepted")


def test_deep_nonrecursive_replacement() raises:
    var left = String("[") * 4096
    var right = String("]") * 4096
    var doc = document(left + "1" + right)
    var path = String("/0") * 4096
    var nested = json_replace(doc, path, doc)
    assert_equal(len(nested), 8193)
    assert_equal(nested.text(json_pointer(nested, path + path)), "1")
    check(json_replace(nested, path, document("false")), left + "false" + right)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
