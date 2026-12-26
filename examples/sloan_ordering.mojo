"""Order components of a sparse symmetric system and inspect its front."""
from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    sloan_ordering,
    graph_wavefront,
)


def main() raises:
    comptime E = UndirectedEdge
    var g = SimpleUndirectedGraph(
        8, [E(0, 3), E(3, 5), E(0, 2), E(1, 6), E(6, 7)]
    )
    var layout = sloan_ordering[4](g)
    print(layout.order, layout.inverse)
    print(graph_wavefront(g, layout.order).counts)
    var endpoints: List[Tuple[Int, Int]] = [(1, 7), (4, 4), (5, 2)]
    print(sloan_ordering(g, endpoints).order)
