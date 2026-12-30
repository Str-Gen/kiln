"""Extract the dependency closure of a vertex in discovery order."""

from datastructures import CSRGraph, reachable_graph


def main() raises:
    var g = CSRGraph(6, [(2, 4), (2, 0), (0, 5), (4, 3), (3, 2), (1, 2)])
    var closure = reachable_graph(g, 2)
    for i in range(closure.graph().vertex_count()):
        print(i, "was", closure.vertices()[i])
