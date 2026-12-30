"""Time complete ordered merge snapshots and compact merge deltas."""
from std.benchmark import keep
from std.testing import assert_true
from datastructures import (
    JSONDocument,
    json_merge_patch,
    json_merge_all,
    json_merge_diff,
    json_equal,
)
from value_timing import header, measure


def _consume(doc: JSONDocument) raises -> UInt64:
    keep(doc)
    var n = doc.child_count(0)
    var code = UInt64(n)
    for i in [0, n - 1]:
        var name = doc.key(0, i)
        for b in name.as_bytes():
            code = code * 257 + UInt64(b)
        var v = doc.child(0, i)
        code = code * 257 + UInt64(doc.child_count(v))
    return code


def _case(n: Int) raises:
    var a = String("{")
    var b = String("{")
    for i in range(n):
        if i:
            a.write(",")
        a.write('"k', i, '":[', i, ",true]")
        if i % 8 == 0:
            b.write('"k', i, '":[', i, ",false],")
    a.write(',"drop":true}')
    b.write('"drop":null,"last":[0]}')
    var doc = JSONDocument(a.as_bytes())
    var patch = JSONDocument(b.as_bytes())
    var target = json_merge_patch(doc, patch)
    var plan = List[JSONDocument]()
    plan.append(patch.copy())
    plan.append(JSONDocument('{"stage":true}'.as_bytes()))
    plan.append(JSONDocument('{"stage":null,"end":[0]}'.as_bytes()))
    var reset = List[JSONDocument]()
    reset.append(patch.copy())
    reset.append(JSONDocument("false".as_bytes()))
    reset.append(patch.copy())
    var delta = json_merge_diff(doc, target)
    assert_true(json_equal(patch, delta))
    assert_true(json_equal(target, json_merge_patch(doc, delta)))
    var reps = max(1, 512 // n)
    comptime for mode in range(5):

        def run() raises {doc, patch, target, plan, reset, b} -> UInt64:
            comptime if mode == 0:
                return _consume(json_merge_patch(doc, patch))
            elif mode == 1:
                return _consume(json_merge_patch(doc, b))
            elif mode == 2:
                return _consume(json_merge_all(doc, plan))
            elif mode == 3:
                return _consume(json_merge_diff(doc, target))
            else:
                return _consume(json_merge_all(doc, reset))

        for sample in range(-2, 7):
            measure(mode, n, 1, sample, run, repetitions=reps)


def main() raises:
    header()
    for n in [1, 17, 257, 4099]:
        _case(n)
