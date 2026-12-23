"""Color in smallest-last order and check the palette bound."""
from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    greedy_coloring,
    smallest_last_order,
)


def main() raises:
    comptime E = UndirectedEdge
    var g = SimpleUndirectedGraph(4, [E(0, 1), E(1, 2), E(2, 0), E(0, 3)])
    var choice = smallest_last_order(g)
    var result = greedy_coloring(g, choice.order)
    print("by vertex", result.colors)
    print("used", result.color_count, "bound", choice.degeneracy + 1)
