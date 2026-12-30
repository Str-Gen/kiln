"""Compare streamed and retained BFS events, early exits and tree labels."""
from datastructures import (
    AdjacencyListGraph,
    BFSEvent,
    BFSEventKind,
    bfs_events,
    collect_bfs_events,
    breadth_first_search,
    bfs_predecessors,
)
from value_timing import header, measure


def _fold(h: UInt64, e: BFSEvent) -> UInt64:
    var word = (
        3 * e.vertex
        + 5 * (e.target + 1)
        + 7 * (e.row_index + 1)
        + 11 * (e.depth + 1)
    )
    word += 13 * Int(e.kind == BFSEventKind.tree_edge)
    word += 17 * Int(e.kind == BFSEventKind.black_target)
    return 257 * h + UInt64(word)


def _run[mode: Int](g: AdjacencyListGraph, n: Int) raises -> UInt64:
    var h = UInt64(0)
    comptime if mode == 1:
        for e in collect_bfs_events(g, 0):
            h = _fold(h, e)
    elif mode == 3:
        var r = breadth_first_search(g, 0)
        for i in range(n):
            h = 257 * h + UInt64(r.distances[i] + 1)
            h = 257 * h + UInt64(r.parents[i] + 1)
            h = 257 * h + UInt64(r.order[i])
    elif mode == 4:
        var tree = bfs_predecessors(g, 0)
        for i in range(n):
            h = 257 * h + UInt64(tree.distance_to(i) + 1)
            if case .some(e) = tree.edge_to(i):
                h = _fold(h, e)
    else:

        def visit(e: BFSEvent) {mut h, n} -> Bool:
            h = _fold(h, e)
            comptime if mode == 2:
                return e.kind != BFSEventKind.discover or e.vertex != n // 4
            else:
                return True

        _ = bfs_events(g, 0, visit, depth_limit=2 if mode == 5 else Int.max)
    return h


def main() raises:
    header()
    for n in [7, 65, 257, 4099, 65539]:
        var g = AdjacencyListGraph(n)
        for i in range(n):
            g.add_edge(i, (i + 1) % n)
            g.add_edge(i, (i + 17) % n)
            g.add_edge(i, (i + 1) % n)
            g.add_edge(i, i)
        var reps = max(1, 2048 // n)
        comptime for mode in range(6):

            def run() raises {g, n} -> UInt64:
                return _run[mode](g, n)

            for sample in range(-2, 7):
                measure(mode, n, 1, sample, run, repetitions=reps)
