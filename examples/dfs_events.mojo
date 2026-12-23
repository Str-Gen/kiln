"""Stop a directed DFS at the first back edge."""
from datastructures import CSRGraph, DFSEvent, DFSEventKind, dfs_events


def main() raises:
    var g = CSRGraph(4, [(0, 1), (1, 2), (2, 0), (2, 3)])

    def show(e: DFSEvent) -> Bool:
        print(e.kind, e.vertex, e.target)
        return e.kind != DFSEventKind.back_edge

    print("complete", dfs_events(g, show))
