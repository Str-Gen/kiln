from datastructures import UndirectedEdge, connected_components


def main() raises:
    var links: List[UndirectedEdge] = [
        UndirectedEdge(1, 2),
        UndirectedEdge(0, 1),
    ]
    print(connected_components(4, links))
    print(connected_components(0, []))
