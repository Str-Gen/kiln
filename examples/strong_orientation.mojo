from datastructures import UndirectedEdge, strong_orientation


def main() raises:
    var g: List[UndirectedEdge] = [
        UndirectedEdge(0, 1),
        UndirectedEdge(1, 2),
        UndirectedEdge(2, 0),
    ]
    var r = strong_orientation(3, g)
    if r.success():
        for e in r.arcs:
            print(e[0], e[1])
