from datastructures import graph_blocks, UndirectedEdge


def main() raises:
    var links: List[UndirectedEdge] = [
        UndirectedEdge(0, 1),
        UndirectedEdge(1, 2),
        UndirectedEdge(1, 2),
    ]
    var r = graph_blocks(4, links)
    print(r.articulation[1], r.bridge[0], r.bridge[1], r.articulation[3])
