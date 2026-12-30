"""Reject unsupported XML byte widths before lowering vector operations."""
from datastructures import GraphMLData, GraphMLSchema, GraphMLScope


def main() raises:
    var s = GraphMLSchema()
    var name = s.add[String](GraphMLScope.node, "name")
    var record = GraphMLData(s, GraphMLScope.node)
    record.add_text[3](name, "a")
