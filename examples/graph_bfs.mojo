"""BFS traversal of a CSR snapshot using stdlib Lists; not a library algorithm."""

from std.testing import assert_equal
from datastructures import AdjacencyListGraph, CSRGraph


def distances(graph: CSRGraph, start: Int) raises -> List[Int]:
    """O(V+E) BFS with O(V) scratch; -1 marks unreachable vertices."""
    if start < 0 or start >= graph.vertex_count():
        raise Error("start vertex ID out of range")
    var distance = List[Int](length=graph.vertex_count(), fill=-1)
    # A preallocated FIFO with a cursor avoids removing/shifting list fronts.
    var queue = List[Int](capacity=graph.vertex_count())
    queue.append(start)
    distance[start] = 0
    var head = 0
    while head < len(queue):
        var vertex = queue[head]
        head += 1
        for destination in graph.neighbors(vertex):
            if distance[destination] == -1:
                distance[destination] = distance[vertex] + 1
                queue.append(destination)
    return distance^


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
    var result = distances(snapshot, 0)
    var expected = [0, 1, 1, 2, 3, 4, -1]
    for vertex in range(snapshot.vertex_count()):
        assert_equal(result[vertex], expected[vertex])
        print(vertex, result[vertex])
