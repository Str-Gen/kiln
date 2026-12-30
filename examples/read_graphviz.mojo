"""Flatten a nested DOT document and inspect effective attributes."""

from datastructures import read_graphviz


def main() raises:
    var doc = read_graphviz[16](
        'digraph G { node [color=red]; a; { node [color=blue]; a -> "node" ->'
        " b; } c; }"
    )
    ref g = doc.topology
    var graph = g.adjacency()
    for i in range(g.node_count()):
        ref node = g.node(i)
        print(node.name, node.attributes["color"], graph.out_degree(i))
