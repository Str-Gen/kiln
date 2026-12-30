"""Check required fields, detached values and exact pointer diagnostics."""

from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    JSONPatchField,
    JSONPatchError,
    JSONEdit,
    JSONError,
    JSONPointerError,
    JSONTransferError,
    JSONBatchError,
    json_apply,
    json_decode_patch,
)
from json_edit_model import document, check, render

comptime Err = JSONPatchError
comptime F = JSONPatchField


def _detached() raises -> List[JSONEdit]:
    var s = String(
        '[{"value":[{"n":1.00e+9}],"op":"add","path":"/~0"},'
        '{"op":"test","path":"/~0/0","value":{"n":1000000000}},'
        '{"op":"copy","from":"/~0/0","path":"/~0/-"},'
        '{"path":"/~0/1/n","value":-0,"op":"replace"},'
        '{"from":"/~0/0","op":"move","path":"/a~1b"},'
        '{"op":"remove","path":"/a~1b/n","value":true,"extra":2}]'
    )
    return json_decode_patch(document(s))


def test_detached_commands_and_replay() raises:
    var plan = _detached()
    assert_equal(len(plan), 6)
    var source = document("{}")
    for _ in range(2):
        check(json_apply(source, plan), '{"~":[{"n":-0}],"a/b":{}}')
    assert_equal(render(source), String("{}"))
    var empty = json_decode_patch("[]")
    assert_equal(len(empty), 0)
    var root = json_decode_patch('[{"op":"add","path":"","value":null}]')
    check(json_apply(source, root), "null")
    var extras = json_decode_patch(
        '[{"op":"remove","path":"/x","from":false,"extra":1,"extra":2}]'
    )
    check(json_apply(document('{"x":0}'), extras), "{}")


def test_required_and_ambiguous_fields() raises:
    var invalid: List[String] = [
        "null",
        "{}",
        '{"op":false}',
        '{"op":"Add"}',
        '{"op":"remove"}',
        '{"op":"add","path":1}',
        '{"op":"add","path":""}',
        '{"op":"move","path":"/x"}',
        '{"op":"copy","path":"","from":[]}',
        '{"op":"test","op":"test","path":"","value":1}',
        '{"op":"remove","path":"","p\\u0061th":""}',
        '{"op":"copy","path":"","from":"","from":""}',
        '{"op":"add","path":"","value":1,"value":2}',
        '{"op":"replace","path":"","value":[{"x":1,"x":1}]}',
        '{"op":"add","path":"abc","value":1}',
        '{"op":"move","path":"","from":"/α~2"}',
    ]
    var reasons: List[Err] = [
        Err.operation(1),
        Err.missing(1, F.op),
        Err.not_string(1, F.op),
        Err.unknown_operation(1),
        Err.missing(1, F.path),
        Err.not_string(1, F.path),
        Err.missing(1, F.value),
        Err.missing(1, F.source),
        Err.not_string(1, F.source),
        Err.duplicate(1, F.op),
        Err.duplicate(1, F.path),
        Err.duplicate(1, F.source),
        Err.duplicate(1, F.value),
        Err.ambiguous_value(1),
        Err.pointer(1, F.path, JSONPointerError.missing_slash()),
        Err.pointer(1, F.source, JSONPointerError.invalid_escape(3)),
    ]
    for i in range(len(invalid)):
        var text = String('[{"op":"remove","path":"/x"},', invalid[i], ",null]")
        with assert_raises(error=reasons[i]):
            _ = json_decode_patch(text)
        var parsed = document(text)
        with assert_raises(error=reasons[i]):
            _ = json_decode_patch(parsed)


def test_depth_and_late_errors() raises:
    with assert_raises(error=Err.expected_array()):
        _ = json_decode_patch("{}")
    with assert_raises(error=Err.json(JSONError.invalid_depth())):
        _ = json_decode_patch("[]", -1)
    with assert_raises(error=Err.json(JSONError.depth_limit(1))):
        _ = json_decode_patch("[{}]", 1)
    with assert_raises():
        _ = json_decode_patch("")
    var deep = String("[") * 11000 + "1" + String("]") * 11000
    var plan = json_decode_patch(
        String('[{"op":"add","path":"","value":', deep, "}]"), 12000
    )
    assert_equal(render(json_apply(document("null"), plan)), deep)
    var bad = json_decode_patch('[{"op":"remove","path":"/01"}]')
    var reason = JSONTransferError.target(JSONPointerError.invalid_index(2))
    var array = document("[0]")
    with assert_raises(error=JSONBatchError(0, reason)):
        _ = json_apply(array, bad)
    check(json_apply(document('{"01":4}'), bad), "{}")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
