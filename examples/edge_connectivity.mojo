"""Find a smallest set of link failures that disconnects a network."""
from datastructures import UndirectedEdge, edge_connectivity


def main() raises:
    comptime E = UndirectedEdge
    var e: List[E] = [
        E(0, 1),
        E(1, 2),
        E(2, 0),
        E(2, 3),
        E(2, 3),
        E(3, 4),
        E(4, 5),
        E(5, 3),
    ]
    var cut = edge_connectivity(6, e)
    print("minimum failures", len(cut))
    print("original links", cut.edge_indices)
    print("side containing vertex zero", cut.side)
