"""Map a multigraph to new vertex IDs and recover original arc positions."""

from datastructures import CSRGraph, relabel_graph


def main() raises:
    var g = CSRGraph(4, [(1, 0), (0, 0), (1, 0), (2, 1)])
    var labels = [2, 0, 1, 3]
    var copy = relabel_graph(g, labels)
    for u in range(copy.graph().vertex_count()):
        for i in range(copy.graph().out_degree(u)):
            print(
                u, copy.graph().neighbor_at(u, i), copy.original_position(u, i)
            )
