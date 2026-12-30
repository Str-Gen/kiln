"""Golden patch bytes, width tails, every output capacity and plan replay."""

from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    JSONPatchField,
    JSONPatchError,
    JSONEdit,
    JSONPointerError,
    json_apply,
    json_decode_patch,
    json_encode_patch,
)
from json_edit_model import document, check, render

comptime Err = JSONPatchError
comptime F = JSONPatchField


def test_compact_order_and_replay() raises:
    var p = List[JSONEdit]()
    p.append(JSONEdit.add("/a", document('[1e9999,{"z":true,"a":null}]')))
    p.append(JSONEdit.test("/a/0", document("10e9998")))
    p.append(JSONEdit.copy_from("/a/1", "/x"))
    p.append(JSONEdit.move_from("/a/1", "/y"))
    p.append(JSONEdit.replace("/x/z", document('"🌐"')))
    p.append(JSONEdit.remove("/y"))
    var expected = String(
        '[{"op":"add","path":"/a","value":[1e9999,{"z":true,"a":null}]},'
        '{"op":"test","path":"/a/0","value":10e9998},'
        '{"op":"copy","path":"/x","from":"/a/1"},'
        '{"op":"move","path":"/y","from":"/a/1"},'
        '{"op":"replace","path":"/x/z","value":"🌐"},'
        '{"op":"remove","path":"/y"}]'
    )
    var s = json_encode_patch(p)
    assert_equal(s, expected)
    var replay = json_decode_patch(s)
    assert_equal(json_encode_patch[32](replay), s)
    var input = document("{}")
    check(json_apply(input, replay), '{"a":[1e9999],"x":{"z":"🌐","a":null}}')
    assert_equal(
        render(json_apply(input, p)), render(json_apply(input, replay))
    )
    for n in range(s.byte_length()):
        with assert_raises(error=Err.output_limit()):
            _ = json_encode_patch[16](p, max_bytes=n)
    assert_equal(json_encode_patch(p, max_bytes=s.byte_length()), s)


def _paths[w: Int]() raises:
    for pad in range(131):
        var p = List[JSONEdit]()
        var path = String("/") + String("k") * pad + 'α"\\\n\t\0~0~1'
        var expected = (
            String('[{"op":"add","path":"/')
            + String("k") * pad
            + 'α\\"\\\\\\n\\t\\u0000~0~1","value":"a\\tb"}]'
        )
        p.append(JSONEdit.add(path.copy(), document('"a\\tb"')))
        var s = json_encode_patch[w](p)
        assert_equal(s, expected)
        assert_equal(json_encode_patch(json_decode_patch(s)), s)
        with assert_raises(error=Err.output_limit()):
            _ = json_encode_patch[w](p, max_bytes=pad + 18)
        assert_equal(json_encode_patch[w](p, max_bytes=s.byte_length()), s)


def test_tails_and_escapes() raises:
    comptime for w in [1, 2, 4, 8, 16, 32, 64]:
        _paths[w]()


def test_limits_bad_fields_and_empty() raises:
    var p = List[JSONEdit]()
    assert_equal(json_encode_patch(p, max_bytes=2), String("[]"))
    with assert_raises(error=Err.invalid_limit()):
        _ = json_encode_patch(p, max_bytes=-1)
    with assert_raises(error=Err.output_limit()):
        _ = json_encode_patch(p, max_bytes=1)
    p.append(JSONEdit.remove("/"))
    p.append(JSONEdit.copy_from("/a~", "/y"))
    with assert_raises(
        error=Err.pointer(1, F.source, JSONPointerError.invalid_escape(2))
    ):
        _ = json_encode_patch(p)
    p[1] = JSONEdit.remove("no")
    with assert_raises(
        error=Err.pointer(1, F.path, JSONPointerError.missing_slash())
    ):
        _ = json_encode_patch(p)
    p[1] = JSONEdit.test("", document('{"a":1,"a":2}'))
    with assert_raises(error=Err.ambiguous_value(1)):
        _ = json_encode_patch(p)
    p[1] = JSONEdit.replace(
        "", document(String("[") * 12000 + "1" + String("]") * 12000)
    )
    var s = json_encode_patch(p)
    assert_equal(json_encode_patch(json_decode_patch(s, 13000)), s)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
