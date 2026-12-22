"""Distinguish a cut vertex from a neighbor on a cycle."""
from datastructures import BlockCutForest, UndirectedEdge


def main() raises:
    comptime E = UndirectedEdge
    var g = BlockCutForest(5, [E(0, 1), E(1, 2), E(2, 0), E(2, 3), E(3, 4)])
    print("blocks", g.block_count())
    print("remove 1", g.connected_after_removal(0, 4, 1))
    print("remove 2", g.connected_after_removal(0, 4, 2))
    print("cut", g.separates(0, 4, 3))
