from datastructures import (
    UndirectedEdge,
    planarity,
    is_kuratowski_subdivision,
    is_planar_rotation,
)

comptime Edge = UndirectedEdge


def main() raises:
    var edges = List[Edge]()
    for x in range(3):
        for y in range(3, 6):
            edges.append(Edge(x, y))
    var blocked = planarity(6, edges)
    print(is_kuratowski_subdivision(6, edges, blocked.obstruction))
    _ = edges.pop()
    var drawing = planarity(6, edges)
    print(is_planar_rotation(6, edges, drawing.rotation))
    print(drawing.rotation[0])
