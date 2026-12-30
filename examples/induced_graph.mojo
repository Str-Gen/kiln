"""Keep a selected set of vertices in caller order."""

from datastructures import CSRGraph, induced_graph


def main() raises:
    var g = CSRGraph(5, [(0, 3), (3, 0), (3, 2), (3, 0), (1, 0)])
    var selected = induced_graph(g, [3, 4, 0])
    for u in range(selected.graph().vertex_count()):
        print(u, "was", selected.vertices()[u])
        for i in range(selected.graph().out_degree(u)):
            print("  to", selected.graph().neighbor_at(u, i))
