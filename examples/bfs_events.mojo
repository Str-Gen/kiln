"""Stop immediately after discovering a requested vertex."""
from datastructures import (
    AdjacencyListGraph,
    BFSEvent,
    BFSEventKind,
    bfs_events,
)


def main() raises:
    var g = AdjacencyListGraph(4)
    g.add_edge(0, 1)
    g.add_edge(1, 2)
    g.add_edge(2, 3)
    var distance = -1

    def search(e: BFSEvent) {mut distance} -> Bool:
        if e.kind == BFSEventKind.discover and e.vertex == 2:
            distance = e.depth
            return False
        return True

    var completed = bfs_events(g, 0, search)
    print(completed, distance)
