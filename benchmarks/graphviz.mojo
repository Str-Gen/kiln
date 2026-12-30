"""Whole DOT documents and scalar or SIMD literal label scans."""
from std.benchmark import keep
from std.testing import assert_equal
from datastructures import (
    AdjacencyListGraph,
    GraphOutputEdge,
    GraphvizAttributes,
    GraphvizProperties,
    write_graphviz,
    write_graphviz_label,
)
from value_timing import header, measure


@fieldwise_init
struct _Labels(GraphvizProperties):
    def node(mut self, v: Int, mut attrs: GraphvizAttributes) raises:
        attrs.add("label", String("Station ", v))

    def edge(
        mut self, e: GraphOutputEdge, mut attrs: GraphvizAttributes
    ) raises:
        attrs.add("label", "cost 1")


def _consume(text: String) -> UInt64:
    keep(text)
    var data = text.as_bytes()
    return (
        UInt64(len(data))
        + 257 * UInt64(data[len(data) // 2])
        + 17 * UInt64(data[0])
        + 3 * UInt64(data[len(data) - 1])
    )


def _documents(n: Int) raises:
    var g = AdjacencyListGraph(n)
    for i in range(n):
        g.add_edge(i, (17 * i + 3) % n)
        g.add_edge(i, (i + 1) % n)
    var graph = g.to_csr()

    def plain() raises {graph} -> UInt64:
        var out = String()
        write_graphviz(out, graph)
        return _consume(out)

    def labels() raises {graph} -> UInt64:
        var out = String()
        var policy = _Labels()
        write_graphviz(out, graph, policy)
        return _consume(out)

    var reps = max(1, 512 // n)
    for sample in range(-2, 7):
        measure(0, n, 1, sample, plain, repetitions=reps)
        measure(1, n, 1, sample, labels, repetitions=reps)


def _literal[width: Int](mode: Int, text: StringSpan, expected: String) raises:
    var n = text.byte_length()
    var actual = String()
    write_graphviz_label[width](actual, text)
    assert_equal(actual, expected)

    def escape() raises {text} -> UInt64:
        var out = String()
        write_graphviz_label[width](out, text)
        return _consume(out)

    var reps = max(1, 32768 // n)
    for sample in range(-2, 7):
        measure(mode, n, width, sample, escape, repetitions=reps)


def _labels(n: Int, period: Int, mode: Int) raises:
    var bytes = List[UInt8](length=n + 1, fill=120)
    bytes[1] = 33
    if period:
        for i in range(1, n, period):
            bytes[1 + i] = 34
    var buffer = String(from_utf8=Span(bytes))
    var text = StringSpan(buffer)[byte=1:]
    var expected = String()
    write_graphviz_label[1](expected, text)
    comptime for w in [1, 8, 16, 32, 64]:
        _literal[w](mode, text, expected)


def main() raises:
    header()
    for n in [7, 65, 257, 4099, 65539]:
        _documents(n)
        _labels(n, 0, 2)
        _labels(n, 257, 3)
        _labels(n, 8, 4)
