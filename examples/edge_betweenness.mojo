"""Split undirected route credit among parallel tracks."""
from datastructures import UndirectedEdge, edge_betweenness


def main() raises:
    comptime E = UndirectedEdge
    var e: List[E] = [E(0, 1), E(1, 0), E(1, 2), E(2, 2)]
    print(edge_betweenness(3, e))
    print(edge_betweenness(3, e, normalized=True))
