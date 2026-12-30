"""Whole GraphML documents with generated keys and XML text profiles."""
from std.benchmark import keep
from datastructures import (
    AdjacencyListGraph,
    CSRGraph,
    GraphMLSchema,
    GraphMLScope,
    GraphMLKey,
    GraphMLData,
    GraphMLProperties,
    GraphOutputEdge,
    write_graphml,
)
from value_timing import header, measure


@fieldwise_init
struct _Numeric(GraphMLProperties, Movable):
    var rank: GraphMLKey[Int]
    var cost: GraphMLKey[Int32]

    def node(mut self, v: Int, mut fields: GraphMLData) raises:
        fields.add(self.rank, 11 * v)

    def edge(mut self, edge: GraphOutputEdge, mut fields: GraphMLData) raises:
        fields.add(self.cost, Int32((edge.source + edge.target) % 17))


@fieldwise_init
struct _Labels[width: Int](GraphMLProperties, Movable):
    var name: GraphMLKey[String]
    var text: String

    def node(mut self, v: Int, mut fields: GraphMLData) raises:
        fields.add_text[Self.width](self.name, self.text)


def _consume(text: String) -> UInt64:
    keep(text)
    var data = text.as_bytes()
    var total = UInt64(len(data))
    for k in range(1, 8):
        total += UInt64(data[len(data) * k // 8]) * UInt64(17 * k + 1)
    return total


def _run(n: Int) raises:
    var g = AdjacencyListGraph(n)
    for i in range(n):
        g.add_edge(i, (17 * i + 3) % n)
        g.add_edge(i, (i + 1) % n)
    var graph = g.to_csr()
    var numbers = GraphMLSchema()
    var num = _Numeric(
        numbers.add[Int](GraphMLScope.node, "a"),
        numbers.add[Int32](GraphMLScope.edge, "b"),
    )

    def plain() raises {graph} -> UInt64:
        var out = String()
        write_graphml(out, graph)
        return _consume(out)

    def numeric() raises {graph, numbers, mut num} -> UInt64:
        var out = String()
        write_graphml(out, graph, numbers, num)
        return _consume(out)

    var reps = max(1, 256 // n)
    for sample in range(-2, 7):
        measure(0, n, 1, sample, plain, repetitions=reps)
        measure(1, n, 1, sample, numeric, repetitions=reps)
    comptime for width in [1, 16, 32, 64]:
        _text[width](n, graph)


def _text[width: Int](n: Int, graph: CSRGraph) raises:
    var labels = GraphMLSchema()
    var key = labels.add[String](GraphMLScope.node, "label")
    var sparse = _Labels[width](key.copy(), String())
    var dense = _Labels[width](key^, String())
    for i in range(257):
        if i % 101 == 3:
            sparse.text.write("&")
        else:
            sparse.text.write("a")
        if i % 5 == 1:
            dense.text.write("<")
        else:
            dense.text.write("z")

    def light() raises {graph, labels, mut sparse} -> UInt64:
        var out = String()
        write_graphml(out, graph, labels, sparse)
        return _consume(out)

    def heavy() raises {graph, labels, mut dense} -> UInt64:
        var out = String()
        write_graphml(out, graph, labels, dense)
        return _consume(out)

    var reps = max(1, 256 // n)
    for sample in range(-2, 7):
        measure(2, n, width, sample, light, repetitions=reps)
        measure(3, n, width, sample, heavy, repetitions=reps)


def main() raises:
    header()
    for n in [7, 65, 257, 4099, 16387]:
        _run(n)
