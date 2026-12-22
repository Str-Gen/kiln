from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    triangle_counts,
)


def main() raises:
    var g = SimpleUndirectedGraph(
        4, [UndirectedEdge(0, 1), UndirectedEdge(1, 2), UndirectedEdge(2, 0)]
    )
    var t = triangle_counts(g)
    print(t.per_vertex, Int(t.total))
