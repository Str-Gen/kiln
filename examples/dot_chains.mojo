"""Build named undirected edges with a loop and a repeated pair."""

from datastructures import DOTTopology


def main() raises:
    var topology = DOTTopology(False)
    var path: List[String] = ["A", "B", "B", "A"]
    print(topology.add_chain(path))
    var graph = topology.adjacency()
    for i in range(graph.vertex_count()):
        print(topology.node(i).name, graph.out_degree(i))
