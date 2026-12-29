"""A string intermediate cannot be used as an integer edge ID."""
from datastructures import DenseVertexMap, EdgePropertyMap, compose_properties


def main() raises:
    var names = DenseVertexMap[String](["station"])
    var distances = EdgePropertyMap[Int]([0], [1])
    _ = compose_properties(names, distances)
