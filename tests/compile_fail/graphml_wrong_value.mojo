"""A numeric key cannot accept a string value."""
from datastructures import GraphMLSchema, GraphMLData, GraphMLScope


def main() raises:
    var schema = GraphMLSchema()
    var n = schema.add[Int](GraphMLScope.node, "n")
    var data = GraphMLData(schema, GraphMLScope.node)
    data.add(n, String("7"))
