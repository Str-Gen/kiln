"""Plain pointer add dispatches by parent and never creates intermediate nodes."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import json_add, json_pointer, JSONPointerError
from json_edit_model import document, check, render


def test_ordered_members() raises:
    var doc = document("{}")
    var names = List[String]()
    var values = Dict[String, Int]()
    for i in range(175):
        var key = String("x~/") + String((i * 43) % 79)
        var path = String("/x~0~1") + String((i * 43) % 79)
        if key not in values:
            names.append(key.copy())
        values[key.copy()] = i
        doc = json_add(doc, path, document(String(i)))
        var fields = List[String]()
        for k in names:
            fields.append(String('"') + k + '":' + String(values[k]))
        check(doc, String("{") + StringSpan(",").join(fields) + "}")
        assert_equal(doc.text(json_pointer(doc, path)), String(i))


def test_arrays() raises:
    var items = List[String]()
    var doc = document('{"":[[],0]}')
    for i in range(100):
        var pos = (i * 13 + 19) % (i + 1)
        var token = String(pos)
        if i % 5 == 0:
            pos = i
            token = String("-")
        var entry = String("[") + String(i) + ",null]"
        items.insert(pos, entry.copy())
        doc = json_add(doc, String("//0/") + token, document(entry))
        check(doc, String('{"":[[') + StringSpan(",").join(items) + "],0]}")


def test_root_alias_and_errors() raises:
    var base = document('{"-":0,"x":1,"x":2,"a":[],"b":true}')
    var before = render(base)
    var value = document("1.20e+03")
    check(json_add(base, "", value), "1.20e+03")
    check(
        json_add(base, "/-", value),
        '{"-":1.20e+03,"x":1,"x":2,"a":[],"b":true}',
    )
    check(json_add(document("{}"), "/", base), String('{"":') + before + "}")
    check(
        json_add(base, "/a/0", base),
        String('{"-":0,"x":1,"x":2,"a":[') + before + '],"b":true}',
    )
    for path, err in [
        (String("a"), JSONPointerError.missing_slash()),
        (String("/x"), JSONPointerError.ambiguous_key(1)),
        (String("/missing/z"), JSONPointerError.missing_key(1)),
        (String("/missing/~"), JSONPointerError.invalid_escape(9)),
        (String("/a/1"), JSONPointerError.index_out_of_range(3)),
        (String("/a/00"), JSONPointerError.invalid_index(4)),
        (String("/a/-/0"), JSONPointerError.past_end(3)),
        (String("/b/0"), JSONPointerError.scalar(3)),
    ]:
        with assert_raises(error=err):
            _ = json_add(base, path, value)
        assert_equal(render(base), before)
        check(value, "1.20e+03")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
