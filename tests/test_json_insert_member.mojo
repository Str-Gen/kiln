"""New keys are decoded exactly once and appended after existing members."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import json_insert_member, json_pointer, JSONPointerError
from json_edit_model import document, check, render


def test_all_short_keys() raises:
    var base = document('{"before":[{}],"p":{"head":{"x":4}},"tail":true}')
    var value = document('[{"child":null},2]')
    var symbols: List[String] = ["a", "/", "~", "0", "1"]
    for n in range(5):
        for j in range(5**n):
            var k = j
            var name = String()
            for _ in range(n):
                name += symbols[k % 5]
                k //= 5
            var escaped = name.replace("~", "~0").replace("/", "~1")
            var path = String("/p/") + escaped
            var changed = json_insert_member(base, path, value)
            check(
                changed,
                String('{"before":[{}],"p":{"head":{"x":4},"')
                + name
                + '":[{"child":null},2]},"tail":true}',
            )
            assert_equal(changed.text(json_pointer(changed, path + "/1")), "2")
            with assert_raises(error=JSONPointerError.key_exists(3)):
                _ = json_insert_member(changed, path, value)


def test_dictionary_model() raises:
    var doc = document("{}")
    var entries = Dict[String, Int]()
    var fields = List[String]()
    var rejected = document("false")
    for i in range(150):
        var key = String((i * 37) % 97)
        var path = String("/") + key
        if key in entries:
            with assert_raises(error=JSONPointerError.key_exists(1)):
                _ = json_insert_member(doc, path, rejected)
        else:
            entries[key.copy()] = i
            doc = json_insert_member(doc, path, document(String(i)))
            fields.append(String('"') + key + '":' + String(i))
        assert_equal(doc.child_count(0), len(entries))
        assert_equal(doc.text(doc.member(0, key)), String(entries[key]))
        check(doc, String("{") + StringSpan(",").join(fields) + "}")


def test_alias_and_special_names() raises:
    var doc = document('{"":{},"-":1,"k":2,"k":3}')
    var a = json_insert_member(doc, "//π\0", doc)
    check(a, '{"":{"π\\u0000":{"":{},"-":1,"k":2,"k":3}},"-":1,"k":2,"k":3}')
    var b = json_insert_member(document("{}"), "/", a)
    assert_equal(json_pointer(b, "///π\0/-"), 5)
    check(json_insert_member(document("{}"), "/-", document("0")), '{"-":0}')


def test_failure_priority() raises:
    var doc = document('{"a":[],"b":true,"x":1,"x":null}')
    var before = render(doc)
    for p, e in [
        (String(""), JSONPointerError.no_parent()),
        (String("a"), JSONPointerError.missing_slash()),
        (String("/a/0"), JSONPointerError.not_object(3)),
        (String("/b/"), JSONPointerError.not_object(3)),
        (String("/a/0/z"), JSONPointerError.index_out_of_range(3)),
        (String("/x"), JSONPointerError.ambiguous_key(1)),
        (String("/x/q"), JSONPointerError.ambiguous_key(1)),
        (String("/z/π~"), JSONPointerError.invalid_escape(5)),
        (String("/absent/a"), JSONPointerError.missing_key(1)),
    ]:
        with assert_raises(error=e):
            _ = json_insert_member(doc, p, doc)
        assert_equal(render(doc), before)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
