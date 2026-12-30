"""Ordered merge plans, validated prefixes and detached snapshots."""
from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    JSONDocument,
    JSONMergeError,
    json_merge_patch,
    json_merge_all,
)
from json_edit_model import document, render, check


def test_recreate_and_reset() raises:
    var base = document('{"a":{"b":1},"z":null}')
    var plan = List[JSONDocument]()
    check(json_merge_all(base, plan), render(base))
    plan.append(document('{"a":null}'))
    plan.append(document('{"a":{"q":2}}'))
    plan.append(document('{"a":{"n":3}}'))
    check(json_merge_all(base, plan), '{"z":null,"a":{"q":2,"n":3}}')
    plan.append(document('[{"a":null}]'))
    plan.append(document('{"a":{"q":null}}'))
    check(json_merge_all(base, plan), '{"a":{}}')
    plan.append(document("null"))
    var result = json_merge_all(base, plan)
    plan.clear()
    check(result, "null")
    check(base, '{"a":{"b":1},"z":null}')


def test_validate_skipped_prefix() raises:
    var base = document("null")
    var bad = document('{"n":[{"x":1,"x":2}]}')
    var plan = List[JSONDocument]()
    plan.append(document("[]"))
    plan.append(bad.copy())
    plan.append(bad.copy())
    plan.append(document("true"))
    with assert_raises(error=JSONMergeError.ambiguous_patch(1)):
        _ = json_merge_all(base, plan)
    with assert_raises(error=JSONMergeError.ambiguous_patch(0)):
        _ = json_merge_all(base, ImmSpan(plan)[2:])
    with assert_raises(error=JSONMergeError.ambiguous_source()):
        _ = json_merge_all(bad, plan)
    assert_equal(render(plan[1]), render(bad))


def test_short_plans_and_shared_owner() raises:
    var choices: List[String] = [
        "{}",
        '{"x":null}',
        '{"x":1}',
        '{"x":{"i":true}}',
        "[1,null]",
        "null",
        '{"q":[]}',
        '{"a":1}',
    ]
    var base = document('{"x":{"z":0},"y":2}')
    var steps = List[JSONDocument]()
    for k in range(4096):
        steps.clear()
        var expected = base.copy()
        for i in range(4):
            steps.append(document(choices[(k >> (3 * i)) & 7]))
            expected = json_merge_patch(expected, steps[i])
        assert_equal(render(json_merge_all(base, steps)), render(expected))
    steps.clear()
    steps.append(document('{"x":null,"b":true}'))
    steps.append(document('{"y":0}'))
    check(json_merge_all(steps[0], steps), '{"b":true,"y":0}')


def test_long_run() raises:
    var base = document('{"i":false}')
    var steps = List[JSONDocument]()
    for i in range(20000):
        steps.append(document(String('{"i":', i, "}")))
    check(json_merge_all(base, steps), '{"i":19999}')


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
