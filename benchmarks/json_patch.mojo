"""Measure JSON comparison, guard-only plans and patch conversion."""

from std.benchmark import keep
from std.testing import assert_equal
from datastructures import (
    JSONDocument,
    JSONEdit,
    json_equal,
    json_apply,
    json_encode_patch,
    json_decode_patch,
)
from value_timing import header, measure


def _case(n: Int) raises:
    var left = String("[")
    var right = String("[")
    var plan = List[JSONEdit](capacity=n)
    for i in range(n):
        if i:
            left.write(",")
            right.write(",")
        left.write('{"v":', i, ',"t":true}')
        right.write('{"t":true,"v":', i, "}")
        plan.append(
            JSONEdit.test(
                String("/", i, "/v"), JSONDocument(String(i).as_bytes())
            )
        )
    left.write("]")
    right.write("]")
    var a = JSONDocument(left.as_bytes())
    var b = JSONDocument(right.as_bytes())
    var wire = json_encode_patch(plan)
    var reps = max(2, 512 // n)

    def compare() raises {a, b} -> UInt64:
        keep(a)
        return UInt64(json_equal(a, b))

    def apply() raises {a, plan} -> UInt64:
        var doc = json_apply(a, plan)
        keep(doc)
        return UInt64(doc.child_count(0))

    def decode() raises {wire} -> UInt64:
        var commands = json_decode_patch(wire)
        keep(commands)
        var h = UInt64(len(commands))
        for cmd in commands:
            if case .test(path, _) = cmd:
                h = h * 257 + UInt64(path.byte_length())
        return h

    assert_equal(compare(), UInt64(1))
    assert_equal(apply(), UInt64(n))
    for sample in range(-2, 7):
        measure(0, n, 1, sample, compare, repetitions=reps)
        measure(1, n, 1, sample, apply, repetitions=reps)
        measure(2, n, 1, sample, decode, repetitions=reps)


def _paths[mode: Int](n: Int) raises:
    var edits = List[JSONEdit](capacity=n)
    var fill = String("a") * 130 if mode == 3 else String('aaaa"') * 26
    for i in range(n):
        edits.append(JSONEdit.remove(String("/", fill, i)))
    var expected = json_encode_patch(edits)
    var reps = max(2, 512 // n)
    comptime for width in [1, 16, 32, 64]:

        def encode() raises {edits} -> UInt64:
            var s = json_encode_patch[width](edits)
            keep(s)
            return UInt64(s.byte_length())

        assert_equal(json_encode_patch[width](edits), expected)
        for sample in range(-2, 7):
            measure(mode, n, width, sample, encode, repetitions=reps)


def main() raises:
    header()
    for n in [1, 17, 257, 4099]:
        _case(n)
        _paths[3](n)
        _paths[4](n)
