"""Interleave tests with mutations and verify that failures cannot escape."""

from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import (
    JSONEdit,
    JSONBatchError,
    JSONTransferError,
    JSONAccessError,
    JSONPointerError,
    json_test,
    json_apply,
)
from json_edit_model import document, check, render

comptime Err = JSONTransferError


def test_direct_and_ambiguous() raises:
    var doc = document('{"a/b":{"x":1e3000,"y":0},"v":null}')
    assert_true(json_test(doc, "", doc))
    assert_true(json_test(doc, "/a~1b", document('{"y":-0,"x":10e2999}')))
    assert_false(json_test(doc, "/v", document("false")))
    with assert_raises(error=Err.target(JSONPointerError.missing_key(1))):
        _ = json_test(doc, "/bad", doc)
    var bad = document('{"a":1,"a":2}')
    with assert_raises(error=Err.comparison(JSONAccessError.ambiguous_key)):
        _ = json_test(bad, "", doc)
    with assert_raises(error=Err.target(JSONPointerError.ambiguous_key(1))):
        _ = json_test(bad, "/a", doc)


def test_failed_guard_at_each_step() raises:
    var doc = document('{"x":0}')
    for fail in range(-1, 32):
        var plan = List[JSONEdit]()
        for i in range(32):
            plan.append(
                JSONEdit.test("/x", document(String(i + Int(i == fail))))
            )
            plan.append(JSONEdit.replace("/x", document(String(i + 1))))
        if fail < 0:
            check(json_apply(doc, plan), '{"x":32}')
        else:
            plan.append(JSONEdit.remove("/missing"))
            for _ in range(2):
                with assert_raises(
                    error=JSONBatchError(2 * fail, Err.test_failed())
                ):
                    _ = json_apply(doc, plan)
        assert_equal(render(doc), '{"x":0}')


def test_only_tests_and_error_paths() raises:
    var doc = document('[{"x":true}]')
    var plan = List[JSONEdit]()
    for _ in range(1000):
        plan.append(JSONEdit.test("/0/x", document("true")))
    check(json_apply(doc, plan), '[{"x":true}]')
    plan.append(JSONEdit.test("/-", doc.copy()))
    with assert_raises(
        error=JSONBatchError(1000, Err.target(JSONPointerError.past_end(1)))
    ):
        _ = json_apply(doc, plan)
    plan.clear()
    plan.append(JSONEdit.test("", document('{"x":1,"x":0}')))
    with assert_raises(
        error=JSONBatchError(0, Err.comparison(JSONAccessError.ambiguous_key))
    ):
        _ = json_apply(doc, plan)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
