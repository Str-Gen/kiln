"""Add isolated vertices to a DOT subgraph."""
from datastructures import AdjacencyListGraph, write_graphviz_nodes


def main() raises:
    var g = AdjacencyListGraph(4)
    var out = String("graph G {\nsubgraph cluster_left {\n")
    write_graphviz_nodes(out, g.vertex_count())
    out.write("}\n}\n")
    print(out, end="")
