"""Dependency ordering and a complete iterative DFS forest."""
from datastructures import (
    AdjacencyListGraph,
    depth_first_search,
    topological_order,
)


def main() raises:
    var graph = AdjacencyListGraph(5)
    graph.add_edge(0, 2)
    graph.add_edge(1, 2)
    graph.add_edge(2, 3)
    var forest = depth_first_search(graph)
    print("Forest roots:", forest.roots)
    print("Discovery:", forest.discovery_order)
    print("Finish:", forest.finish_order)
    print("Dependency order:", topological_order(graph.to_csr()))
    graph.add_edge(3, 1)
    print("Cycle detected:", depth_first_search(graph).has_cycle)
    try:
        _ = topological_order(graph)
    except:
        print("Cannot order cyclic dependencies")
