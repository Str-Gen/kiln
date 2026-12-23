"""Streaming projections against raw spans, the owned tree and JSON Pointer."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.collections import ImmSpan
from datastructures import (
    JSONFieldStream,
    JSONFieldPart,
    JSONDocument,
    JSONError,
    JSONValidator,
    json_pointer,
)


def _window(
    mut query: JSONFieldStream,
    data: ImmSpan[UInt8, _],
    mut parts: List[JSONFieldPart],
) raises JSONError:
    def emit(part: JSONFieldPart) {mut parts}:
        parts.append(part)

    query.feed(data, emit)


def _check_parts(
    data: ImmSpan[UInt8, _],
    parts: List[JSONFieldPart],
    records: List[Int],
    indices: List[Int],
    expected: List[String],
) raises:
    var field = 0
    var prev = 0
    var bytes = List[UInt8]()
    for item in parts:
        assert_true(field < len(records))
        assert_equal(item.record, records[field])
        assert_equal(item.field, indices[field])
        assert_true(
            item.start >= prev
            and item.end >= item.start
            and item.end <= len(data)
        )
        if len(bytes):
            assert_equal(item.start, prev)
        bytes.extend(data[item.start : item.end])
        prev = item.end
        if item.is_final:
            assert_true(bytes[:] == expected[field].as_bytes())
            bytes.clear()
            field += 1
    assert_equal(field, len(expected))
    assert_equal(len(bytes), 0)


def test_field_stream_every_split() raises:
    var input = StringSpan(
        ' [ 42 , {"ignore":[{"a":0}], "\\u0061" : -2.0e+4 , "hi": " x \\u0041'
        ' ", "a":null},[{"a":4}],{"a" : [ 1, {"a": 0} ], "":false, "hi":'
        ' {"x":true}} ] '
    ).as_bytes()
    var names: List[String] = ["a", "hi", "", "a"]
    var records: List[Int] = [1, 1, 1, 3, 3, 3]
    var ids: List[Int] = [0, 1, 0, 0, 2, 1]
    var expected: List[String] = [
        "-2.0e+4",
        '" x \\u0041 "',
        "null",
        '[ 1, {"a": 0} ]',
        "false",
        '{"x":true}',
    ]
    var query = JSONFieldStream(names)
    names[0] = "changed"
    for cut in range(len(input) + 1):
        query.reset()
        var parts = List[JSONFieldPart]()
        _window(query, input[:cut], parts)
        assert_equal(query.consumed(), cut)
        for part in parts:
            assert_true(part.end <= cut)
        var count = len(parts)
        _window(query, input[cut:cut], parts)
        assert_equal(len(parts), count)
        _window(query, input[cut:], parts)
        for j in range(count, len(parts)):
            assert_true(parts[j].start >= cut)
        query.finish()
        _check_parts(input, parts, records, ids, expected)


def test_tree_and_pointer_projection() raises:
    var text = String("[")
    for k in range(129):
        if k:
            text.write(",")
        text.write('{"a/b":', k, ',"skip":{"a/b":999},"tag":"v', k, '"}')
    text.write("]")
    var data = text.as_bytes()
    var doc = JSONDocument(data)
    var names: List[String] = ["tag", "a/b", "absent"]
    var expected = List[String]()
    var records = List[Int]()
    var ids = List[Int]()
    for i in range(doc.child_count(0)):
        var parent = doc.child(0, i)
        var node = json_pointer(doc, String("/") + String(i) + "/a~1b")
        assert_equal(node, doc.member(parent, String("a/b")))
        expected.append(doc.text(node))
        expected.append(
            String('"') + doc.text(doc.member(parent, String("tag"))) + '"'
        )
        records.append(i)
        records.append(i)
        ids.append(1)
        ids.append(0)
    for size in [1, 2, 3, 7, 31, 255, 1024, len(data)]:
        var query = JSONFieldStream(names)
        var parts = List[JSONFieldPart]()
        for i in range(0, len(data), size):
            _window(query, data[i : min(i + size, len(data))], parts)
        query.finish()
        _check_parts(data, parts, records, ids, expected)


def test_field_utf8_and_cross_chunk_escapes() raises:
    var input = StringSpan(
        '{"\\uD834\\uDD1E":"a","𝄞":"b","\\u0000":-0,"\\u0061\\u0061":null}'
    ).as_bytes()
    var names: List[String] = ["𝄞", "\0", "aa"]
    var query = JSONFieldStream(names)
    var parts = List[JSONFieldPart]()
    for j in range(len(input)):
        _window(query, input[j : j + 1], parts)
    query.finish()
    var records: List[Int] = [0, 0, 0, 0]
    var ids: List[Int] = [0, 0, 1, 2]
    var expected: List[String] = ['"a"', '"b"', "-0", "null"]
    _check_parts(input, parts, records, ids, expected)


def test_field_invalid_skipped_subtrees() raises:
    var names: List[String] = ["a"]
    var query = JSONFieldStream(names, 3)
    var parts = List[JSONFieldPart]()
    for text in [
        '{"a":3,"skip":[1,]}',
        '{"a":3,"skip":[[[]]]}',
        '{"a":3,"skip":"\\uD800x"}',
        '{"a":3,"skip":1e}',
        '{"a":3,"skip":[',
    ]:
        var data = StringSpan(text).as_bytes()
        var problem = JSONError.closed()
        try:
            var validator = JSONValidator(3)
            validator.feed(data)
            validator.finish()
        except err:
            problem = err
        assert_true(problem != JSONError.closed())
        for cut in range(len(data) + 1):
            query.reset()
            parts.clear()
            with assert_raises(error=problem):
                _window(query, data[:cut], parts)
                _window(query, data[cut:], parts)
                query.finish()
            with assert_raises(error=JSONError.closed()):
                _window(query, data[:0], parts)
    with assert_raises(error=JSONError.invalid_depth()):
        _ = JSONFieldStream(names, -1)


def test_bounded_stream_storage() raises:
    var names: List[String] = ["a"]
    var query = JSONFieldStream(names, 4)
    var small = 0
    for repeats in [32, 65536]:
        query.reset()
        var text = (
            String('{"')
            + String("a") * repeats
            + '":0,"skip":['
            + String("0,") * repeats
            + '0],"\\u0061":["'
            + String("x") * repeats
            + '"]}'
        )
        var data = text.as_bytes()
        var total = 0
        var count = 0
        var high = query.retained_bytes()

        def visit(item: JSONFieldPart) {mut total, mut count}:
            total += item.end - item.start
            count += Int(item.is_final)

        for i in range(0, len(data), 7):
            query.feed(data[i : min(i + 7, len(data))], visit)
            high = max(high, query.retained_bytes())
        query.finish()
        assert_equal(total, repeats + 4)
        assert_equal(count, 1)
        if repeats == 32:
            small = high
        assert_true(high <= small + 16)
    query.reset()
    var selected = List[JSONFieldPart]()
    _window(query, StringSpan('{"a":123').as_bytes(), selected)
    _window(query, StringSpan("}").as_bytes(), selected)
    query.finish()
    assert_equal(len(selected), 2)
    assert_equal(selected[0].is_final, False)
    assert_equal(selected[1].start, 8)
    assert_equal(selected[1].end, 8)
    assert_true(selected[1].is_final)


def test_empty_selection_and_closed_state() raises:
    var empty = List[String]()
    var query = JSONFieldStream(empty)
    var parts = List[JSONFieldPart]()
    for row in ['{"x":0}', "[{},null]", "42", "true", '""', "[]"]:
        query.reset()
        _window(query, StringSpan(row).as_bytes(), parts)
        query.finish()
        with assert_raises(error=JSONError.closed()):
            query.finish()
        assert_equal(len(parts), 0)
    query.reset()
    with assert_raises(error=JSONError.unexpected_end(0)):
        query.finish()
    query.reset()
    var invalid: List[UInt8] = [123, 34, 120, 34, 58, 34, 255, 34, 125]
    with assert_raises(error=JSONError.invalid_utf8(6)):
        _window(query, invalid, parts)
    assert_equal(query.consumed(), 6)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
