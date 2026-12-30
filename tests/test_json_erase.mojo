"""Subtree removal preserves ordering and repairs preorder indices."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    json_insert_member,
    json_insert_element,
    json_erase,
    json_pointer,
    JSONPointerError,
)
from json_edit_model import document, check, render


def test_all_removals() raises:
    var fields = List[String]()
    var values = List[String]()
    for i in range(32):
        var value = String('{"x":[') + String(i) + ",false]}"
        fields.append(String('"') + String(i) + '":' + value)
        values.append(value^)
        var a = document(String("[") + StringSpan(",").join(values) + "]")
        var b = document(String("{") + StringSpan(",").join(fields) + "}")
        for k in range(i + 1):
            var path = String("/") + String(k)
            var expect = values.copy()
            _ = expect.pop(k)
            check(
                json_erase(a, path),
                String("[") + StringSpan(",").join(expect) + "]",
            )
            var model = fields.copy()
            _ = model.pop(k)
            var erased = json_erase(b, path)
            check(erased, String("{") + StringSpan(",").join(model) + "}")
            with assert_raises(error=JSONPointerError.missing_key(1)):
                _ = json_pointer(erased, path)


def test_inverse_and_order() raises:
    var raw = String('{"keep":1,"a/b":[[],2,{}],"~":{"":true},"tail":[0]}')
    var doc = document(raw)
    var value = document('[{"x":[]},true]')
    for key in ["/", "/~0/π", "/a~1b/2/~1", "/0", "/-"]:
        check(json_erase(json_insert_member(doc, key, value), key), raw)
    for i in range(4):
        var path = String("/a~1b/") + String(i)
        check(json_erase(json_insert_element(doc, path, value), path), raw)
    var copy = doc.copy()
    for path in ["/~0/", "/a~1b/2", "/a~1b/0", "/a~1b/0", "/tail/0", "/keep"]:
        copy = json_erase(copy, path)
    check(copy, '{"a/b":[],"~":{},"tail":[]}')
    check(doc, raw)


def test_deep_and_invalid() raises:
    var doc = document(String("[") * 8192 + "true" + String("]") * 8192)
    var path = String("/0") * 4096
    var shorter = json_erase(doc, path)
    assert_equal(len(shorter), 4096)
    assert_equal(render(shorter), String("[") * 4096 + String("]") * 4096)
    var dupe = document('{"x":1,"x":2,"":[],"-":false}')
    check(json_erase(dupe, "/-"), '{"x":1,"x":2,"":[]}')
    var before = render(dupe)
    with assert_raises(error=JSONPointerError.no_parent()):
        _ = json_erase(dupe, "")
    for p in [
        "z",
        "/x",
        "/x/w",
        "/missing/~4",
        "//-",
        "//01",
        "//0",
        "/-/",
        "//18446744073709551616",
    ]:
        try:
            _ = json_pointer(dupe, p)
        except e:
            with assert_raises(error=e):
                _ = json_erase(dupe, p)
            assert_equal(render(dupe), before)
            continue
        raise Error("bad pointer accepted")


def test_small_object_transitions() raises:
    for s in ["", "π", "a/b", "~1", "x", "0"]:
        var key = String(s)
        var path = String("/") + key.replace("~", "~0").replace("/", "~1")
        var begin = String('{"') + key + '":{"inner":true}}'
        var doc = document(begin)
        var other = document("17")
        for _ in range(3):
            var two = json_insert_member(doc, "/second", other)
            check(two, String('{"') + key + '":{"inner":true},"second":17}')
            check(json_erase(two, path), '{"second":17}')
            doc = json_erase(two, "/second")
            check(doc, begin)
            with assert_raises(error=JSONPointerError.key_exists(1)):
                _ = json_insert_member(doc, path, other)
            var empty = json_erase(doc, path)
            check(empty, "{}")
            doc = json_insert_member(empty, path, document('{"inner":true}'))
            check(doc, begin)
    var duplicate = document('{"same":0,"\\u0073ame":1,"after":2}')
    var saved = json_erase(duplicate, "/after")
    check(saved, '{"same":0,"same":1}')
    with assert_raises(error=JSONPointerError.ambiguous_key(1)):
        _ = json_pointer(saved, "/same")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
