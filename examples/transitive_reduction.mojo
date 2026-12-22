from datastructures import AdjacencyListGraph, transitive_reduction


def main() raises:
    var deps = AdjacencyListGraph(4)
    deps.add_edge(0, 2)
    deps.add_edge(0, 1)
    deps.add_edge(1, 2)
    var direct = transitive_reduction(deps)
    print(direct.edge_count(), direct.out_degree(3))
