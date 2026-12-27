"""Use an addressable Fibonacci queue with weighted directed edges."""

from datastructures import dijkstra, WeightedEdge, FibonacciDijkstraQueue


def main() raises:
    var roads: List[WeightedEdge] = [
        WeightedEdge(0, 1, 7),
        WeightedEdge(0, 2, 2),
        WeightedEdge(2, 1, 1),
    ]
    var paths = dijkstra[FibonacciDijkstraQueue](3, roads, 0)
    print(paths.distances)
    print(paths.parent_edges)
