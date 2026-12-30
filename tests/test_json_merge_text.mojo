"""Wire errors, ownership and parser parity for Merge Patch."""

from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    JSONDocument,
    JSONMergeError,
    JSONError,
    JSONNumbers,
    json_merge_patch,
)
from json_edit_model import document, render, check


def _detached() raises -> JSONDocument:
    var before = document('{"λ":null,"x":1}')
    var change = String(' {"\\u03bb":1e-2,"x":null} ')
    var result = json_merge_patch(before, change)
    return result^


def test_decoded_and_unaligned() raises:
    check(_detached(), '{"λ":1e-2}')
    var base = document('{"a":1,"b":2}')
    for n in range(129):
        var source = String(
            "!" + String(" ") * n + '{"b":[false],"a":null,"é":"α"}!?'
        )
        var span = ImmSpan(source.as_bytes())[1 : len(source.as_bytes()) - 2]
        var result = json_merge_patch(base, span)
        check(result, '{"b":[false],"é":"α"}')
    assert_equal(render(base), '{"a":1,"b":2}')


def test_bytes_and_depth() raises:
    var base = document('[{"a":[1]}]')
    var bad: List[UInt8] = [34, 192, 128, 34]
    with assert_raises(error=JSONMergeError.json(JSONError.invalid_utf8(1))):
        _ = json_merge_patch(base, bad)
    with assert_raises(error=JSONMergeError.json(JSONError.unexpected_end(1))):
        _ = json_merge_patch(base, " ")
    with assert_raises(error=JSONMergeError.json(JSONError.invalid_depth())):
        _ = json_merge_patch(base, "{}", -1)
    with assert_raises(error=JSONMergeError.json(JSONError.depth_limit(5))):
        _ = json_merge_patch(base, '{"a":[]}', 1)
    with assert_raises(error=JSONMergeError.json(JSONError.duplicate_key(7))):
        _ = json_merge_patch(base, '{"a":1,"\\u0061":null}')
    check(json_merge_patch(base, "null", 0), "null")
    check(json_merge_patch(base, '{"a":[]}', 2), '{"a":[]}')


def test_error_precedence_and_number_policy() raises:
    var base = document('{"a":1,"a":2}')
    with assert_raises(error=JSONMergeError.json(JSONError.unexpected_end(0))):
        _ = json_merge_patch(base, "")
    with assert_raises(error=JSONMergeError.ambiguous_source()):
        _ = json_merge_patch(base, "null")
    var scalar = document("4e700")
    check(json_merge_patch(scalar, "1e500"), "1e500")
    with assert_raises(error=JSONMergeError.json(JSONError.number_range(1))):
        _ = json_merge_patch(scalar, "[1e500]", numbers=JSONNumbers.finite)
    check(json_merge_patch(scalar, "[2]", numbers=JSONNumbers.finite), "[2]")


def test_every_prefix_matches_parser() raises:
    var base = document("null")
    var s = String(' {"a":[0,"\\uD83C\\uDF30",{"b":false}],"α":2}')
    var bytes = s.as_bytes()
    for n in range(len(bytes)):
        try:
            _ = JSONDocument(bytes[:n])
        except err:
            with assert_raises(error=JSONMergeError.json(err)):
                _ = json_merge_patch(base, bytes[:n])
            continue
        raise Error("proper prefix accepted")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
