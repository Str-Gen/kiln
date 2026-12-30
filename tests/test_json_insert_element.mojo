"""Insert at every boundary. Append by length or dash and preserve order."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import json_insert_element, json_pointer, JSONPointerError
from json_edit_model import document, check, render


def _text(items: List[String]) -> String:
    return String('{"a/b":[') + StringSpan(",").join(items) + '],"tail":[{},1]}'


def test_all_boundaries() raises:
    var items = List[String]()
    var added = String('{"k":[3,4]}')
    var value = document(added)
    for n in range(36):
        var text = _text(items)
        var doc = document(text)
        for i in range(n + 1):
            var expected = items.copy()
            expected.insert(i, added.copy())
            var path = String("/a~1b/") + String(i)
            var changed = json_insert_element(doc, path, value)
            check(changed, _text(expected))
            assert_equal(
                changed.text(json_pointer(changed, path + "/k/1")), "4"
            )
            if i == n:
                check(
                    json_insert_element(doc, "/a~1b/-", value), _text(expected)
                )
        with assert_raises(error=JSONPointerError.index_out_of_range(6)):
            _ = json_insert_element(
                doc, String("/a~1b/") + String(n + 1), value
            )
        check(doc, text)
        items.append(String("[") + String(n) + ",false]")


def test_self_insert_and_operation_sequence() raises:
    var doc = document("[[1],2]")
    check(json_insert_element(doc, "/0/-", doc), "[[1,[[1],2]],2]")
    var grow = document("[]")
    var model = List[String]()
    for t in range(128):
        var k = (t * 137 + 59) % (t + 1)
        var text = String(t)
        grow = json_insert_element(
            grow, String("/") + String(k), document(text)
        )
        model.insert(k, text^)
        check(grow, String("[") + StringSpan(",").join(model) + "]")


def test_errors_are_transactional() raises:
    var doc = document('{"é":[[]],"q":true}')
    var before = render(doc)
    for path, e in [
        (String(""), JSONPointerError.no_parent()),
        (String("/-"), JSONPointerError.not_array(1)),
        (String("/q/0"), JSONPointerError.not_array(3)),
        (String("/é/"), JSONPointerError.invalid_index(4)),
        (String("/é/00"), JSONPointerError.invalid_index(5)),
        (String("/é/-1"), JSONPointerError.invalid_index(4)),
        (String("/é/~1"), JSONPointerError.invalid_index(4)),
        (String("/é/-/0"), JSONPointerError.past_end(4)),
        (String("/é/0/1"), JSONPointerError.index_out_of_range(6)),
        (String("/é/9223372036854775808"), JSONPointerError.index_overflow(22)),
        (String("/none/~"), JSONPointerError.invalid_escape(6)),
    ]:
        with assert_raises(error=e):
            _ = json_insert_element(doc, path, doc)
        assert_equal(render(doc), before)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
