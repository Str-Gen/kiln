"""Visit a source and its immediate neighbors, without opening their rows."""
from datastructures import AdjacencyListGraph, BFSEventKind, collect_bfs_events


def main() raises:
    var g = AdjacencyListGraph(4)
    for i in range(3):
        g.add_edge(i, i + 1)
    g.add_edge(0, 3)
    for e in collect_bfs_events(g, 0, depth_limit=1):
        if e.kind == BFSEventKind.discover:
            print(e.vertex, e.depth)
