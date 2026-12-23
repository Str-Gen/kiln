from datastructures import AdjacencyListGraph, transitive_closure


def main() raises:
    var deps = AdjacencyListGraph(3)
    deps.add_edge(0, 1)
    deps.add_edge(1, 2)
    var rows = transitive_closure(deps)
    print(rows[0].test(2), rows[0].test(0))
