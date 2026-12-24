"""Keep a dense degree map and sparse application labels off the graph."""
from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    DenseVertexMap,
    SparseVertexMap,
    gather_vertex_properties,
    scatter_vertex_properties,
)


def main() raises:
    comptime E = UndirectedEdge
    var g = SimpleUndirectedGraph(5, [E(0, 4), E(1, 4), E(1, 3)])
    var degree = DenseVertexMap[Int](g.vertex_count(), fill=0)
    var label = SparseVertexMap[String, 16](g.vertex_count())
    for i in range(len(degree)):
        degree.put(i, g.degree(i))
    var vertices: List[Int] = [4, 1]
    var names: List[String] = ["hub", "station"]
    scatter_vertex_properties(label, vertices, names)
    print(gather_vertex_properties[4](degree, g.neighbors(4)))
    print(label.at(1), label.at(4), label.mapped_count())
