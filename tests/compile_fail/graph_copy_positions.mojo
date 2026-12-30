"""A position map cannot outlive its owning graph copy."""
from datastructures import CSRGraph, GraphCopy, relabel_graph


def main() raises:
    var g = CSRGraph(1, [(0, 0)])
    var result = relabel_graph(g, [0])
    var positions = result.positions()
    result = GraphCopy()
    print(positions[0])
