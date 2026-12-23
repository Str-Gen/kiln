"""Collapse a dependency cycle and keep one arc to each successor."""
from datastructures import CSRGraph, strongly_connected_components


def main() raises:
    var g = CSRGraph(5, [(0, 1), (1, 0), (0, 2), (1, 2), (1, 2), (2, 3)])
    var scc = strongly_connected_components(g)
    for c in range(len(scc.components)):
        print(c, scc.components[c], "next", scc.condensation.neighbors(c))
