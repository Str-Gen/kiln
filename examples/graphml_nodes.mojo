"""Reuse storage for nodes with different sets of typed properties."""
from datastructures import (
    GraphMLData,
    GraphMLSchema,
    GraphMLScope,
    write_graphml_node,
)


def main() raises:
    var schema = GraphMLSchema()
    var name = schema.add[String](GraphMLScope.node, "name")
    var score = schema.add[Int](GraphMLScope.node, "score")
    var data = GraphMLData(schema, GraphMLScope.node)
    data.add(name, String("North & East"))
    data.add(score, 8)
    var out = String()
    write_graphml_node(out, 0, data)
    data.clear()
    data.add(name, String("West"))
    write_graphml_node(out, 1, data)
    print(out, end="")
