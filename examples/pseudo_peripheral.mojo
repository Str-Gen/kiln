"""Find a seed in each component and reverse the traversal."""
from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    auto_cuthill_mckee,
    pseudo_peripheral_starts,
)


def main() raises:
    comptime E = UndirectedEdge
    var g = SimpleUndirectedGraph(
        8, [E(0, 7), E(1, 7), E(1, 3), E(0, 6), E(2, 5)]
    )
    print(pseudo_peripheral_starts[4](g))
    var result = auto_cuthill_mckee[4](g)
    print(result.order, result.inverse)
    print(result.original_bandwidth, result.bandwidth)
