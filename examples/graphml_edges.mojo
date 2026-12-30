"""Two independent directed edges can have the same endpoints."""
from datastructures import (
    GraphMLData,
    GraphMLSchema,
    GraphMLScope,
    GraphOutputEdge,
    write_graphml_edge,
)


def main() raises:
    var s = GraphMLSchema()
    var weight = s.add[Int](GraphMLScope.edge, "weight")
    var values = GraphMLData(s, GraphMLScope.edge)
    var out = String()
    for i in range(2):
        values.clear()
        values.add(weight, 10 + i)
        write_graphml_edge(out, 2, GraphOutputEdge(1, 0, i), values)
    print(out, end="")
