from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    clustering_coefficients,
)


def main() raises:
    var g = SimpleUndirectedGraph(
        5,
        [
            UndirectedEdge(0, 1),
            UndirectedEdge(0, 2),
            UndirectedEdge(1, 2),
            UndirectedEdge(2, 3),
        ],
    )
    var r = clustering_coefficients(g)
    print(r.local, r.mean, r.transitivity)
