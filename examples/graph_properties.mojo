"""Keep a name per vertex and distinct costs on parallel arcs."""

from datastructures import CSRGraph, induced_graph


def main() raises:
    var g = CSRGraph(4, [(2, 0), (0, 2), (2, 1), (2, 0)])
    var result = induced_graph(g, [2, 0])
    var names: List[String] = ["North", "West", "South", "East"]
    var costs: List[Int] = [9, 3, 5, 7]
    print(result.vertex_properties(names))
    print(result.edge_properties[4](costs))
