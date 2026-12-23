from datastructures import SimpleUndirectedGraph, UndirectedEdge, eccentricities


def main() raises:
    var g = SimpleUndirectedGraph(
        4, [UndirectedEdge(0, 1), UndirectedEdge(1, 2)]
    )
    var r = eccentricities(g)
    print(r.distances, r.farthest)
    for part in r.components:
        print(part.radius, part.diameter, part.centers)
