"""RFC 7396 cases, independent ordered rows and immutable inputs."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import json_merge_patch, JSONAccessError
from json_edit_model import document, check, render


def test_merge_examples() raises:
    # Adapted from the fifteen cases in RFC 7396 Appendix A.
    var cases: List[Tuple[String, String, String]] = [
        ('{"a":"b"}', '{"a":"c"}', '{"a":"c"}'),
        ('{"a":"b"}', '{"b":"c"}', '{"a":"b","b":"c"}'),
        ('{"a":"b"}', '{"a":null}', "{}"),
        ('{"a":"b","b":"c"}', '{"a":null}', '{"b":"c"}'),
        ('{"a":["b"]}', '{"a":"c"}', '{"a":"c"}'),
        ('{"a":"c"}', '{"a":["b"]}', '{"a":["b"]}'),
        ('{"a":{"b":"c"}}', '{"a":{"b":"d","c":null}}', '{"a":{"b":"d"}}'),
        ('{"a":[{"b":"c"}]}', '{"a":[1]}', '{"a":[1]}'),
        ('["a","b"]', '["c","d"]', '["c","d"]'),
        ('{"a":"b"}', '["c"]', '["c"]'),
        ('{"a":"foo"}', "null", "null"),
        ('{"a":"foo"}', '"bar"', '"bar"'),
        ('{"e":null}', '{"a":1}', '{"e":null,"a":1}'),
        ("[1,2]", '{"a":"b","c":null}', '{"a":"b"}'),
        ("{}", '{"a":{"bb":{"ccc":null}}}', '{"a":{"bb":{}}}'),
    ]
    for row in cases:
        var source = document(row[0])
        var patch = document(row[1])
        var merged = json_merge_patch(source, patch)
        check(merged, row[2])
        check(json_merge_patch(merged, patch), row[2])
        assert_equal(render(source), row[0])
        assert_equal(render(patch), row[1])


def _flat(code: Int, reverse: Bool) raises -> String:
    var fields = List[String]()
    for i in range(3):
        var index = 2 - i if reverse else i
        var state = code // (4**index) % 4
        if state:
            var token = String("null") if state == 1 else String(state)
            fields.append(String('"', index, '":', token))
    return String("{", StringSpan(",").join(fields), "}")


def test_flat_model() raises:
    for source in range(64):
        var doc = document(_flat(source, False))
        for patch in range(64):
            var pairs = List[String]()
            var added = List[String]()
            for i in range(3):
                var before = source // (4**i) % 4
                var change = patch // (4**i) % 4
                if change == 1 or (not change and not before):
                    continue
                var state = change if change else before
                var token = String("null") if state == 1 else String(state)
                var field = String('"', i, '":', token)
                if before:
                    pairs.append(field^)
                else:
                    added.insert(0, field^)
            pairs.extend(added^)
            var expect = String("{", StringSpan(",").join(pairs), "}")
            var result = json_merge_patch(doc, document(_flat(patch, True)))
            check(result, expect)


def test_keys_and_replacements() raises:
    var doc = document('{"z":true,"":null,"x":1,"a/b":{},"w":100e500}')
    var patch = document(
        '{"x":{"y":null},"z":false,"\\u0061/b":[{"z":null}],"":1.00,"new":2}'
    )
    check(
        json_merge_patch(doc, patch),
        '{"z":false,"":1.00,"x":{},"a/b":[{"z":null}],"w":100e500,"new":2}',
    )
    check(json_merge_patch(doc, doc), '{"z":true,"x":1,"a/b":{},"w":100e500}')
    var bad = document('[{"a":0,"\\u0061":1}]')
    var scalar = document("0")
    with assert_raises(error=JSONAccessError.ambiguous_key):
        _ = json_merge_patch(bad, scalar)
    with assert_raises(error=JSONAccessError.ambiguous_key):
        _ = json_merge_patch(doc, bad)


def test_deep() raises:
    var prefix = String('{"x":') * 12000
    var suffix = String("}") * 12000
    var source = document(String(prefix, '{"b":false}', suffix))
    var patch = document(String(prefix, '{"a":[]}', suffix))
    var result = json_merge_patch(source, patch)
    assert_equal(render(result), String(prefix, '{"b":false,"a":[]}', suffix))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
