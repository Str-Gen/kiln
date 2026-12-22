"""Report at most two maximal cliques under a search budget."""
from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    maximal_cliques,
)


def main() raises:
    comptime E = UndirectedEdge
    var g = SimpleUndirectedGraph(6, [E(0, 1), E(1, 2), E(2, 0), E(2, 3)])
    var left = 2

    def show(vertices: List[Int]) {mut left} -> Bool:
        print(vertices)
        left -= 1
        return left > 0

    var result = maximal_cliques(g, show, max_states=1000)
    print(result.status, result.states, result.reported)
