"""Map parallel edges to separate labels in the order they are emitted."""
from datastructures import (
    AdjacencyListGraph,
    EdgePropertyMap,
    GraphOutputEdge,
    GraphvizAttributes,
    GraphvizProperties,
    write_graphviz,
)


@fieldwise_init
struct Routes(GraphvizProperties, Movable):
    var names: EdgePropertyMap[String]

    def node(mut self, vertex: Int, mut attrs: GraphvizAttributes) raises:
        attrs.add("label", String("Station ", vertex))

    def edge(
        mut self, edge: GraphOutputEdge, mut attrs: GraphvizAttributes
    ) raises:
        attrs.add("label", self.names.at(edge.edge_id))


def main() raises:
    var g = AdjacencyListGraph(2)
    g.add_edge(0, 1)
    g.add_edge(0, 1)
    var routes = Routes(
        EdgePropertyMap[String]([1, 0], ["Local", "Night train"])
    )
    var out = String()
    write_graphviz(out, g, routes)
    print(out, end="")
