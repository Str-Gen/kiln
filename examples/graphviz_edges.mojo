"""A graph snapshot includes isolates, loops and repeated arcs."""
from datastructures import AdjacencyListGraph, write_graphviz


def main() raises:
    var g = AdjacencyListGraph(4)
    g.add_edge(2, 1)
    g.add_edge(0, 0)
    g.add_edge(0, 2)
    g.add_edge(0, 2)
    var out = String()
    write_graphviz(out, g.to_csr())
    print(out, end="")
