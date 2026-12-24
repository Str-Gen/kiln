"""Measure an order on a path with one isolated vertex."""
from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    graph_bandwidth,
    cuthill_mckee,
)


def main() raises:
    comptime E = UndirectedEdge
    var g = SimpleUndirectedGraph(6, [E(0, 4), E(4, 1), E(1, 3), E(3, 2)])
    var result = cuthill_mckee(g, [0, 5])
    var shape = graph_bandwidth[4](g, result.order)
    print(shape.spans)
    print(result.original_bandwidth, shape.bandwidth, shape.profile)
