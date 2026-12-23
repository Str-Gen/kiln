"""Report directed cycles with the least vertex first."""
from datastructures import AdjacencyListGraph, directed_cycles


def main() raises:
    var g = AdjacencyListGraph(4)
    for u, v in [(0, 1), (1, 2), (2, 0), (2, 1), (1, 2), (3, 3)]:
        g.add_edge(u, v)

    def visit(path: List[Int]) -> Bool:
        print(path)
        return True

    var result = directed_cycles(g, visit, max_steps=100)
    print(result.status, result.reported)
