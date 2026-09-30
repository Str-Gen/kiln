"""Unweighted shortest paths through the public traversal API."""

from std.testing import assert_equal
from datastructures import AdjacencyListGraph, breadth_first_search


def main() raises:
    var graph = AdjacencyListGraph(7)
    graph.add_edge(0, 2)
    graph.add_edge(0, 1)
    graph.add_edge(0, 2)  # Parallel edges do not enqueue twice.
    graph.add_edge(1, 3)
    graph.add_edge(2, 3)
    graph.add_edge(3, 3)  # Self-loop does not revisit a vertex.
    graph.add_edge(3, 4)
    graph.add_edge(4, 5)
    var snapshot = graph.to_csr()
    var result = breadth_first_search(snapshot, 0)
    var expected = [0, 1, 1, 2, 3, 4, -1]
    for vertex in range(snapshot.vertex_count()):
        assert_equal(result.distances[vertex], expected[vertex])
        print(vertex, result.distances[vertex])
