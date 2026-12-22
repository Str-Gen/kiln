"""Rank pages with a sink, an isolate and a repeated link."""
from datastructures import CSRGraph, page_rank


def main() raises:
    var g = CSRGraph(4, [(0, 1), (0, 1), (1, 0), (1, 2)])
    var r = page_rank(g, max_iterations=4, damping=0.75)
    print(r.ranks)
    print(r.iterations, r.delta, r.dangling_mass, r.converged)
