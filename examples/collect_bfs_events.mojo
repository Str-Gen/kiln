"""Which parallel edge discovered a vertex?"""
from datastructures import AdjacencyListGraph, BFSEventKind, collect_bfs_events


def main() raises:
    var g = AdjacencyListGraph(3)
    g.add_edge(0, 2)
    g.add_edge(0, 2)
    g.add_edge(2, 1)
    for e in collect_bfs_events(g, 0):
        if e.kind == BFSEventKind.tree_edge:
            print(e.vertex, e.row_index, e.target)
