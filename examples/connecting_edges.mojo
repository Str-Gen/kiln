"""Plan the fewest links needed to connect a network."""

from datastructures import (
    UndirectedEdge,
    connected_components,
    connecting_edges,
)


def main() raises:
    var links: List[UndirectedEdge] = [
        UndirectedEdge(0, 3),
        UndirectedEdge(2, 1),
    ]
    var additions = connecting_edges(5, links)
    for edge in additions:
        print(edge.u, edge.v)
        links.append(edge.copy())
    print(connected_components(5, links))
