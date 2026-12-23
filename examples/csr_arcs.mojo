"""Pack an unsorted edge log without building mutable adjacency rows."""
from datastructures import CSRGraph


def main() raises:
    var arcs: List[Tuple[Int, Int]] = [(2, 1), (0, 0), (2, 3), (2, 1)]
    var graph = CSRGraph(4, arcs)
    for vertex in range(graph.vertex_count()):
        print(vertex, graph.neighbors(vertex))
