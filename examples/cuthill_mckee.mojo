"""Reorder a path, then place an isolated vertex."""
from datastructures import SimpleUndirectedGraph, UndirectedEdge, cuthill_mckee


def main() raises:
    comptime E = UndirectedEdge
    var g = SimpleUndirectedGraph(6, [E(0, 4), E(4, 1), E(1, 3), E(3, 2)])
    var result = cuthill_mckee(g, [0, 5])
    print(result.order, result.inverse)
    print(result.original_bandwidth, result.bandwidth)
