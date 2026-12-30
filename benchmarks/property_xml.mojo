"""Separate XML field decoding, pull lexing, owned reads and serialization."""

from std.benchmark import keep
from std.testing import assert_equal
from datastructures import (
    XMLLexer,
    PropertyTree,
    unescape_xml,
    read_property_xml,
    write_property_xml,
)
from value_timing import header, measure


def _consume(s: String) -> UInt64:
    keep(s)
    var b = s.as_bytes()
    return UInt64(len(b)) * 257 + UInt64(b[len(b) // 2])


def _decode[width: Int](n: Int, mode: Int, s: String, expected: String) raises:
    def run() raises {s} -> UInt64:
        return _consume(unescape_xml[width](s))

    assert_equal(unescape_xml[width](s), expected)
    var reps = max(2, 16384 // n)
    for sample in range(-2, 7):
        measure(mode, n, width, sample, run, repetitions=reps)


def _records[
    width: Int
](n: Int, mode: Int, count: Int, source: String, tree: PropertyTree) raises:
    var reps = max(2, 1024 // n)
    if mode == 3:

        def tokenize() raises {source} -> UInt64:
            var lexer = XMLLexer(source)
            var seen = UInt64(0)
            while True:
                var token = lexer.next[width]()
                if not token:
                    break
                keep(token)
                seen += 1
            return seen

        assert_equal(tokenize(), UInt64(5 * n + 3))
        for sample in range(-2, 7):
            measure(2, n, width, sample, tokenize, repetitions=reps)

    def parse() raises {source} -> UInt64:
        var doc = read_property_xml[width](source)
        keep(doc)
        return UInt64(doc.child_count(doc.child(doc.root(), 0)))

    assert_equal(parse(), UInt64(count))

    def emit() raises {tree} -> UInt64:
        return _consume(write_property_xml[width](tree))

    assert_equal(
        write_property_xml[width](tree),
        String('<?xml version="1.0" encoding="utf-8"?>\n', source),
    )
    for sample in range(-2, 7):
        measure(mode, n, width, sample, parse, repetitions=reps)
        measure(mode + 1, n, width, sample, emit, repetitions=reps)


def main() raises:
    header()
    for n in [1, 17, 257, 4099]:
        var fill = String("z") * n
        var sparse = String(fill, "&amp;", fill)
        var dense = String("x&amp;") * n
        var records = String(
            "<r>", String('<n k="v">1 &amp; 2</n>') * n, "</r>"
        )
        var field = String('<r><n k="v">', sparse, "</n></r>")
        var many = read_property_xml(records)
        var one = read_property_xml(field)
        comptime for j in range(3):
            comptime width = (1, 16, 64)[j]
            _decode[width](n, 0, sparse, String(fill, "&", fill))
            _decode[width](n, 1, dense, String("x&") * n)
            _records[width](n, 3, n, records, many)
            _records[width](n, 5, 1, field, one)
