"""Make a plane tree resilient to any one vertex failure."""

from datastructures import (
    UndirectedEdge,
    augment_biconnected_planar,
    graph_blocks,
    is_planar_rotation,
    planarity,
)


def main() raises:
    var tree: List[UndirectedEdge] = [
        UndirectedEdge(0, 1),
        UndirectedEdge(1, 2),
        UndirectedEdge(2, 3),
        UndirectedEdge(1, 4),
    ]
    var embedding = planarity(5, tree)
    var result = augment_biconnected_planar(5, tree, embedding.rotation)
    print(is_planar_rotation(5, result.edges, result.rotation))
    print(graph_blocks(5, result.edges).articulation)
    for i in range(len(tree), len(result.edges)):
        print(result.edges[i].u, result.edges[i].v)
