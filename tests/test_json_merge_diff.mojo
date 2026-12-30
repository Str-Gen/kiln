"""Round trips, ordered tombstones and the null representability boundary."""

from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    JSONMergeError,
    json_merge_diff,
    json_merge_patch,
    json_equal,
)
from json_edit_model import document, render, check


def _case(before: StringSpan, after: StringSpan, expected: StringSpan) raises:
    var source = document(before)
    var target = document(after)
    var patch = json_merge_diff(source, target)
    check(patch, expected)
    assert_true(json_equal(json_merge_patch(source, patch), target))
    check(source, before)
    check(target, after)


def test_patch_shape() raises:
    _case(
        '{"r":1,"d":0,"q":{"x":1,"y":2},"z":[1],"a":true}',
        '{"q":{"x":1.0,"z":3},"b":{},"r":1e0,"a":false}',
        '{"d":null,"z":null,"q":{"y":null,"z":3},"b":{},"a":false}',
    )
    _case(
        '{"":{"x":null},"o":{"k":1},"z":1e500,"a":[1,null]}',
        '{"a":[1.00,null],"z":10e499,"":{"x":null},"o":{"k":1}}',
        "{}",
    )
    _case("null", '{"x":{},"a":{"b":[]}}', '{"x":{},"a":{"b":[]}}')
    _case('{"x":false}', '{"x":{}}', '{"x":{}}')
    _case("{}", "[]", "[]")
    _case("null", "null", "null")
    _case("2.0", "2", "2")
    _case("[]", '[{"x":null}]', '[{"x":null}]')
    _case('{"a":1}', "{}", '{"a":null}')
    _case(
        '{"x":{"j":1,"é":null}}', '{"x":{"\\u00e9":null}}', '{"x":{"j":null}}'
    )


def test_null_diagnostics_and_duplicates() raises:
    var base = document('{"y":0,"x":null}')
    var target = document('{"x":null,"q":{"k":null},"y":null}')
    with assert_raises(error=JSONMergeError.unrepresentable_null(3)):
        _ = json_merge_diff(base, target)
    var nested = document('{"x":{"p":{"v":null}}}')
    with assert_raises(error=JSONMergeError.unrepresentable_null(3)):
        _ = json_merge_diff(base, nested)
    var bad = document('[{"k":true,"k":null}]')
    with assert_raises(error=JSONMergeError.ambiguous_target()):
        _ = json_merge_diff(base, bad)
    with assert_raises(error=JSONMergeError.ambiguous_source()):
        _ = json_merge_diff(bad, bad)
    check(json_merge_diff(base, base), "{}")


def _flat(code: Int) -> String:
    var s = String("{")
    for i in range(3):
        var v = (code >> (2 * i)) & 3
        if not v:
            continue
        if s.byte_length() > 1:
            s.write(",")
        s.write('"', i, '":')
        if v == 1:
            s.write("null")
        else:
            s.write(v)
    s.write("}")
    return s^


def test_representable_flat_objects() raises:
    for old in range(64):
        var source = document(_flat(old))
        for goal in range(64):
            var target = document(_flat(goal))
            var bad = -1
            var count = 0
            var changes = 0
            for i in range(3):
                var before = (old >> (2 * i)) & 3
                var after = (goal >> (2 * i)) & 3
                count += Int(after != 0)
                changes += Int(before != after)
                if after == 1 and before != 1 and bad < 0:
                    bad = count
            if bad >= 0:
                with assert_raises(
                    error=JSONMergeError.unrepresentable_null(bad)
                ):
                    _ = json_merge_diff(source, target)
            else:
                var patch = json_merge_diff(source, target)
                assert_equal(patch.child_count(0), changes)
                assert_true(json_equal(json_merge_patch(source, patch), target))


def test_deep_delta() raises:
    var left = String('{"x":') * 12000
    var right = String("}") * 12000
    var before = document(String(left, "1", right))
    var after = document(String(left, "2", right))
    var patch = json_merge_diff(before, after)
    assert_equal(render(patch), render(after))
    check(json_merge_diff(before, before), "{}")
    assert_true(json_equal(json_merge_patch(before, patch), after))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
