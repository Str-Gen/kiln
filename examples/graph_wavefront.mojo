"""Compare active rows under two orders of the same graph."""
from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    graph_wavefront,
    smallest_last_order,
    auto_cuthill_mckee,
)


def main() raises:
    comptime E = UndirectedEdge
    var g = SimpleUndirectedGraph(
        6, [E(0, 1), E(0, 2), E(0, 3), E(0, 4), E(0, 5)]
    )
    var first = smallest_last_order(g)
    var second = auto_cuthill_mckee(g)
    for order in [first.order.copy(), second.order.copy()]:
        var shape = graph_wavefront[4](g, order)
        print(shape.counts, shape.peak, shape.mean, shape.rms)
