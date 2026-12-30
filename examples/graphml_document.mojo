"""A reusable policy writes typed node and edge fields."""
from datastructures import (
    AdjacencyListGraph,
    GraphMLData,
    GraphMLKey,
    GraphMLProperties,
    GraphMLSchema,
    GraphMLScope,
    GraphOutputEdge,
    write_graphml,
)


@fieldwise_init
struct LinkInfo(GraphMLProperties, Movable):
    var station: GraphMLKey[String]
    var cost: GraphMLKey[Int]

    def node(mut self, v: Int, mut fields: GraphMLData) raises:
        fields.add(self.station, String("Stop ", v))

    def edge(mut self, edge: GraphOutputEdge, mut fields: GraphMLData) raises:
        fields.add(self.cost, 3 + edge.edge_id)


def main() raises:
    var g = AdjacencyListGraph(3)
    g.add_edge(0, 1)
    g.add_edge(0, 2)
    var s = GraphMLSchema()
    var info = LinkInfo(
        s.add[String](GraphMLScope.node, "name"),
        s.add[Int](GraphMLScope.edge, "cost"),
    )
    var out = String()
    write_graphml(out, g, s, info)
    print(out, end="")
