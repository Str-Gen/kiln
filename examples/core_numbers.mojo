"""Find the dense core of a graph with a two-edge tail and an isolate."""
from datastructures import SimpleUndirectedGraph, UndirectedEdge, core_numbers


def main() raises:
    comptime E = UndirectedEdge
    var g = SimpleUndirectedGraph(
        6, [E(0, 1), E(1, 2), E(2, 0), E(2, 3), E(3, 4)]
    )
    print(core_numbers(g))
