"""Save a shortest path using the exact original row positions."""
from datastructures import AdjacencyListGraph, bfs_predecessors


def main() raises:
    var g = AdjacencyListGraph(4)
    g.add_edge(0, 0)
    g.add_edge(0, 1)
    g.add_edge(0, 1)
    g.add_edge(1, 3)
    var tree = bfs_predecessors(g, 0)
    _ = g^
    for e in tree.path_to(3):
        print(e.vertex, e.row_index, e.target)
