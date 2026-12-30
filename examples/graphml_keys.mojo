"""Declare two typed fields named cost in separate GraphML domains."""
from datastructures import GraphMLSchema, GraphMLScope


def main() raises:
    var schema = GraphMLSchema()
    _ = schema.add[String](GraphMLScope.graph, "route")
    _ = schema.add[Int32](GraphMLScope.node, "cost")
    _ = schema.add[Float64](GraphMLScope.edge, "cost")
    print(String(schema), end="")
