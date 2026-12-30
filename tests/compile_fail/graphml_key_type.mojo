"""GraphML keys cannot declare arbitrary types as text implicitly."""
from datastructures import GraphMLSchema, GraphMLScope


def main() raises:
    var schema = GraphMLSchema()
    _ = schema.add[List[Int]](GraphMLScope.node, "unknown")
