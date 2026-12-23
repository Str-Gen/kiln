"""Show a minimum-degree certificate and a coloring order."""
from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    smallest_last_order,
)


def main() raises:
    comptime E = UndirectedEdge
    var g = SimpleUndirectedGraph(5, [E(0, 1), E(1, 2), E(2, 0), E(1, 3)])
    var result = smallest_last_order(g)
    print("order", result.order)
    print("degeneracy", result.degeneracy)
    print("witness", result.order[: result.witness_size])
