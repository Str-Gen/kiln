"""Arc property IDs are integer positions."""
from datastructures import DenseVertexMap, GraphCopy, keyed_properties


def main() raises:
    var g = GraphCopy()
    var v = DenseVertexMap[Int](List[Int]())
    var e = Dict[String, Int]()
    _ = g.read_properties(v, keyed_properties(e))
