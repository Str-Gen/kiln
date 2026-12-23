"""Pick the first nearest service and trace a shortest route."""
from datastructures import CSRGraph, multi_source_bfs


def main() raises:
    var g = CSRGraph(6, [(0, 2), (1, 3), (2, 4), (3, 4)])
    var result = multi_source_bfs(g, [1, 0, 1])
    print("nearest", result.owners[4], "hops", result.distances[4])
    print("route", result.path_to(4))
    print("unreachable", result.path_to(5))
